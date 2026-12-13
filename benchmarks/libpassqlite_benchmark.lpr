program libpassqlite_benchmark;

{$mode objfpc}{$H+}

uses
  SysUtils, DateUtils, libpassqlite, sqlite3.database, sqlite3.builder,
  sqlite3.schema, sqlite3.query, sqlite3.result, sqlite3.result_row,
  sqlite3.insert, sqlite3.select, sqlite3.update, sqlite3.delete;

type
  TBenchProc = procedure (N : Integer);

var
  OldMM, CountingMM : TMemoryManager;
  AllocCount : QWord = 0;
  Sink : Int64 = 0;

function CountingGetMem(Size : PtrUInt) : Pointer;
begin
  Inc(AllocCount);
  Result := OldMM.GetMem(Size);
end;

function CountingAllocMem(Size : PtrUInt) : Pointer;
begin
  Inc(AllocCount);
  Result := OldMM.AllocMem(Size);
end;

function NewDatabase : TSQLite3Database;
begin
  Result := TSQLite3Database.Create(':memory:',
    [TSQLite3Database.TConnectFlag.SQLITE_OPEN_CREATE]);
  Result.Query('CREATE TABLE t (id INTEGER PRIMARY KEY, n INTEGER, ' +
    'txt TEXT);').Run.Free;
end;

function NewBuilder : TSQLite3Builder;
var
  Schema : TSQLite3Schema;
begin
  Result := TSQLite3Builder.Create(':memory:',
    [TSQLite3Builder.TConnectFlag.SQLITE_OPEN_CREATE]);
  Schema := TSQLite3Schema.Create;
  Schema.Id.Integer('n').Text('txt');
  Result.Table('t').New(Schema);
  Schema.Free;
end;

procedure Fill (ADatabase : TSQLite3Database; N : Integer);
var
  Query : TSQLite3Query;
  i : Integer;
begin
  Query := ADatabase.Query('BEGIN;');
  Query.Run;
  Query.Free;
  Query := ADatabase.Query('INSERT INTO t (n, txt) VALUES (?, ?);');
  for i := 1 to N do
  begin
    Query.Reset;
    Query.Bind(1, i).Bind(2, 'row value').Run;
  end;
  Query.Free;
  Query := ADatabase.Query('COMMIT;');
  Query.Run;
  Query.Free;
end;

procedure BenchOpenClose (N : Integer);
var
  Database : TSQLite3Database;
  i : Integer;
begin
  for i := 1 to N do
  begin
    Database := TSQLite3Database.Create(':memory:',
      [TSQLite3Database.TConnectFlag.SQLITE_OPEN_CREATE]);
    Database.Free;
  end;
end;

procedure BenchRawInsert (N : Integer);
var
  Database : TSQLite3Database;
  Statement : psqlite3_stmt;
  i : Integer;
begin
  Database := NewDatabase;
  sqlite3_exec(Database.Handle, 'BEGIN;', nil, nil, nil);
  sqlite3_prepare_v2(Database.Handle,
    'INSERT INTO t (n, txt) VALUES (?, ?);', -1, @Statement, nil);
  for i := 1 to N do
  begin
    sqlite3_reset(Statement);
    sqlite3_bind_int(Statement, 1, i);
    sqlite3_bind_text(Statement, 2, 'row value', 9,
      xDel_callback(SQLITE_TRANSIENT));
    sqlite3_step(Statement);
  end;
  sqlite3_finalize(Statement);
  sqlite3_exec(Database.Handle, 'COMMIT;', nil, nil, nil);
  Database.Free;
end;

procedure BenchQueryInsert (N : Integer);
var
  Database : TSQLite3Database;
begin
  Database := NewDatabase;
  Fill(Database, N);
  Database.Free;
end;

procedure BenchQueryPrepare (N : Integer);
var
  Database : TSQLite3Database;
  i : Integer;
begin
  Database := NewDatabase;
  for i := 1 to N do
    Database.Query('SELECT n FROM t WHERE id = ?;').Free;
  Database.Free;
end;

procedure BenchQueryIterateIndex (N : Integer);
var
  Database : TSQLite3Database;
  Row : TSQLite3ResultRow;
begin
  Database := NewDatabase;
  Fill(Database, N);
  for Row in Database.Query('SELECT n, txt FROM t;').Run do
    Inc(Sink, Row.GetIntegerValue(0) + Length(Row.GetStringValue(1)));
  Database.Free;
end;

procedure BenchQueryIterateName (N : Integer);
var
  Database : TSQLite3Database;
  Row : TSQLite3ResultRow;
begin
  Database := NewDatabase;
  Fill(Database, N);
  for Row in Database.Query('SELECT n, txt FROM t;').Run do
    Inc(Sink, Row.GetIntegerValue('n') + Length(Row.GetStringValue('txt')));
  Database.Free;
end;

procedure BenchQueryLookup (N : Integer);
var
  Database : TSQLite3Database;
  Query : TSQLite3Query;
  i : Integer;
begin
  Database := NewDatabase;
  Fill(Database, 1000);
  Query := Database.Query('SELECT n FROM t WHERE id = ?;');
  for i := 1 to N do
  begin
    Query.Reset;
    Inc(Sink, Query.Bind(1, (i mod 1000) + 1).Run.FirstRow.Row
      .GetIntegerValue(0));
  end;
  Database.Free;
end;

procedure BenchBuilderInsert (N : Integer);
var
  Builder : TSQLite3Builder;
  Insert : TSQLite3Insert;
  i : Integer;
begin
  Builder := NewBuilder;
  Builder.BeginTransaction;
  for i := 1 to N do
  begin
    Insert := Builder.Table('t').Insert;
    Insert.Value('n', i).Value('txt', 'row value').Get;
    Insert.Free;
  end;
  Builder.EndTransaction;
  Builder.Free;
end;

procedure BenchBuilderInsertRows (N : Integer);
var
  Builder : TSQLite3Builder;
  Insert : TSQLite3Insert;
  i, j : Integer;
begin
  Builder := NewBuilder;
  Builder.BeginTransaction;
  for i := 1 to N div 100 do
  begin
    Insert := Builder.Table('t').Insert.Column('n', SQLITE_INTEGER)
      .Column('txt', SQLITE_TEXT);
    for j := 1 to 100 do
      Insert.Row.Value(j).Value('row value');
    Insert.Get;
    Insert.Free;
  end;
  Builder.EndTransaction;
  Builder.Free;
end;

procedure BenchBuilderSelect (N : Integer);
var
  Builder : TSQLite3Builder;
  Select : TSQLite3Select;
  Row : TSQLite3ResultRow;
  i : Integer;
begin
  Builder := NewBuilder;
  Builder.BeginTransaction;
  for i := 1 to 1000 do
    Builder.Table('t').Insert.Value('n', i).Value('txt', 'row value').Get;
  Builder.EndTransaction;
  Builder.Table('t').Free;
  for i := 1 to N do
  begin
    Select := Builder.Table('t').Select.Field('n').Field('txt')
      .Where('id', (i mod 1000) + 1);
    for Row in Select.Get do
      Inc(Sink, Row.GetIntegerValue('n'));
    Select.Free;
  end;
  Builder.Free;
end;

procedure BenchBuilderUpdate (N : Integer);
var
  Builder : TSQLite3Builder;
  Update : TSQLite3Update;
  i : Integer;
begin
  Builder := NewBuilder;
  Builder.Table('t').Insert.Value('n', 0).Value('txt', 'row value').Get;
  Builder.BeginTransaction;
  for i := 1 to N do
  begin
    Update := Builder.Table('t').Update.Value('n', i).Where('id', 1);
    Inc(Sink, Update.Get);
    Update.Free;
  end;
  Builder.EndTransaction;
  Builder.Free;
end;

procedure BenchBuilderDelete (N : Integer);
var
  Builder : TSQLite3Builder;
  Delete : TSQLite3Delete;
  i : Integer;
begin
  Builder := NewBuilder;
  Builder.BeginTransaction;
  for i := 1 to N do
  begin
    Delete := Builder.Table('t').Delete.Where('id', i);
    Inc(Sink, Delete.Get);
    Delete.Free;
  end;
  Builder.EndTransaction;
  Builder.Free;
end;

procedure Run(const AName : String; AProc : TBenchProc; N : Integer);
var
  start : TDateTime;
  ms : Int64;
  allocs : QWord;
  heapBefore, leaked : PtrInt;
begin
  AProc(N div 100);
  heapBefore := GetFPCHeapStatus.CurrHeapUsed;
  AllocCount := 0;
  start := Now;
  AProc(N);
  ms := MilliSecondsBetween(Now, start);
  allocs := AllocCount;
  leaked := PtrInt(GetFPCHeapStatus.CurrHeapUsed) - heapBefore;
  WriteLn(Format('%-26s %10d %8d %12.1f %10.2f %14d',
    [AName, N, ms, ms * 1e6 / N, allocs / N, leaked]));
end;

var
  Scale : Integer = 1;

begin
  if ParamCount > 0 then
    Scale := StrToIntDef(ParamStr(1), 1);

  GetMemoryManager(OldMM);
  CountingMM := OldMM;
  CountingMM.GetMem := @CountingGetMem;
  CountingMM.AllocMem := @CountingAllocMem;
  SetMemoryManager(CountingMM);

  WriteLn(Format('%-26s %10s %8s %12s %10s %14s',
    ['benchmark', 'n', 'ms', 'ns/op', 'allocs/op', 'leaked bytes']));
  Run('open/close :memory:', @BenchOpenClose, 20000 * Scale);
  Run('raw C API insert', @BenchRawInsert, 500000 * Scale);
  Run('TSQLite3Query insert', @BenchQueryInsert, 500000 * Scale);
  Run('TSQLite3Query prepare', @BenchQueryPrepare, 200000 * Scale);
  Run('for-in by index', @BenchQueryIterateIndex, 500000 * Scale);
  Run('for-in by name', @BenchQueryIterateName, 500000 * Scale);
  Run('prepared lookup', @BenchQueryLookup, 500000 * Scale);
  Run('builder insert', @BenchBuilderInsert, 200000 * Scale);
  Run('builder insert 100 rows', @BenchBuilderInsertRows, 200000 * Scale);
  Run('builder select where', @BenchBuilderSelect, 100000 * Scale);
  Run('builder update', @BenchBuilderUpdate, 200000 * Scale);
  Run('builder delete', @BenchBuilderDelete, 200000 * Scale);

  SetMemoryManager(OldMM);
  if Sink = 0 then
    WriteLn;
end.
