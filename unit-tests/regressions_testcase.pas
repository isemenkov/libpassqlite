(******************************************************************************)
(*                                libPasSQLite                                *)
(*               object pascal wrapper around SQLite library                  *)
(*                                                                            *)
(* Copyright (c) 2020 - 2021                                Ivan Semenkov     *)
(* https://github.com/isemenkov/libpassqlite                ivan@semenkov.pro *)
(*                                                          Ukraine           *)
(******************************************************************************)
(*                                                                            *)
(* This source  is free software;  you can redistribute  it and/or modify  it *)
(* under the terms of the GNU General Public License as published by the Free *)
(* Software Foundation; either version 3 of the License.                      *)
(*                                                                            *)
(* This code is distributed in the  hope that it will  be useful, but WITHOUT *)
(* ANY  WARRANTY;  without even  the implied  warranty of MERCHANTABILITY  or *)
(* FITNESS FOR A PARTICULAR PURPOSE.  See the  GNU General Public License for *)
(* more details.                                                              *)
(*                                                                            *)
(* A copy  of the  GNU General Public License is available  on the World Wide *)
(* Web at <http://www.gnu.org/copyleft/gpl.html>. You  can also obtain  it by *)
(* writing to the Free Software Foundation, Inc., 51  Franklin Street - Fifth *)
(* Floor, Boston, MA 02110-1335, USA.                                         *)
(*                                                                            *)
(******************************************************************************)
unit regressions_testcase;

{$IFDEF FPC}
  {$mode objfpc}{$H+}
{$ENDIF}

interface

uses
  Classes, SysUtils, libpassqlite, sqlite3.database, sqlite3.builder,
  sqlite3.schema, sqlite3.query, sqlite3.result, sqlite3.result_row,
  sqlite3.insert, sqlite3.table, sqlite3.select
  {$IFDEF FPC}, fpcunit, testregistry{$ELSE}, TestFramework{$ENDIF};

type
  { Fails a test which leaves heap memory allocated. }
  TLeakCheckTestCase = class(TTestCase)
  protected
    {$IFDEF FPC}
    procedure RunBare; override;
    {$ENDIF}
  public
    {$IFNDEF FPC}
    procedure AssertTrue (ACondition : Boolean);
    procedure AssertFalse (ACondition : Boolean);
    procedure AssertEquals (Expected, Actual : Integer); overload;
    procedure AssertEquals (Expected, Actual : String); overload;
    {$ENDIF}
  end;

  TQueryRegressionTestCase = class(TLeakCheckTestCase)
  private
    FDatabase : TSQLite3Database;
    procedure Exec (ASQL : String);
    function SelectText (ASQL : String) : String;
    function SelectInt (ASQL : String) : Int64;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure BindEmptyString_StoresEmptyText;
    procedure BindString_RebindManyTimes_HeapDoesNotGrow;
    procedure Utf8Text_RoundTrips;
    procedure StepError_IsReported;
    procedure PrepareError_IsReported;
    procedure RunTwice_ReusesResultAndRestarts;
    procedure HasRowTwice_DoesNotSkipRows;
    procedure NextRow_WalksAllRows;
    procedure NullText_ReturnsEmptyString;
    procedure UnknownColumn_ReportsError;
    procedure Int64_RoundTrips;
    procedure BlobRange_CopiesData;
    procedure BlobByte_OutOfRange_ReturnsZero;
    procedure FreeChildrenBeforeOwner_NoDoubleFree;
    procedure TransientDestructor_IsCalled;
  end;

  TBuilderRegressionTestCase = class(TLeakCheckTestCase)
  private
    FBuilder : TSQLite3Builder;
    FSchema : TSQLite3Schema;
    function Count (ATable : String) : Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Table_SameName_ReturnsSameObject;
    procedure Table_FreedEarly_IsRecreated;
    procedure Drop_RemovesTable;
    procedure DropIfExists_RemovesTable;
    procedure Rename_RenamesTable;
    procedure CheckSchema_MissingColumn_ReturnsFalse;
    procedure CheckSchema_ExtraColumn_ReturnsFalse;
    procedure InsertStream_StoresContent;
    procedure InsertRowStream_StoresContent;
    procedure UpdateStream_StoresContent;
    procedure InsertRow_TooManyValues_Raises;
    procedure InsertRow_TooFewValues_Raises;
    procedure InsertEmpty_ReturnsZero;
    procedure OrWhere_UsesOr;
    procedure OffsetWithoutLimit_SkipsRows;
    procedure NamedTransaction_Commit_Commits;
    procedure NamedTransaction_Rollback_EndsTransaction;
    procedure SelectNested_ResultsIndependent;
  end;

implementation

const
  MemoryDatabase = ':memory:';

procedure TransientDestructorCallback (APtr : Pointer); cdecl;
begin
  PInteger(APtr)^ := PInteger(APtr)^ + 1;
end;

{ TLeakCheckTestCase }

{$IFDEF FPC}
procedure TLeakCheckTestCase.RunBare;
var
  HeapUsed : PtrUInt;
begin
  HeapUsed := GetFPCHeapStatus.CurrHeapUsed;
  inherited RunBare;
  if GetFPCHeapStatus.CurrHeapUsed <> HeapUsed then
    Fail(Format('Heap leak: %d bytes', 
      [PtrInt(GetFPCHeapStatus.CurrHeapUsed) - PtrInt(HeapUsed)]));
end;
{$ENDIF}

{$IFNDEF FPC}
procedure TLeakCheckTestCase.AssertTrue (ACondition : Boolean);
begin
  CheckTrue(ACondition);
end;

procedure TLeakCheckTestCase.AssertFalse (ACondition : Boolean);
begin
  CheckFalse(ACondition);
end;

procedure TLeakCheckTestCase.AssertEquals (Expected, Actual : Integer);
begin
  CheckEquals(Expected, Actual);
end;

procedure TLeakCheckTestCase.AssertEquals (Expected, Actual : String);
begin
  CheckEquals(Expected, Actual);
end;
{$ENDIF}

{ TQueryRegressionTestCase }

procedure TQueryRegressionTestCase.SetUp;
begin
  inherited SetUp;
  FDatabase := TSQLite3Database.Create(MemoryDatabase,
    [TSQLite3Database.TConnectFlag.SQLITE_OPEN_CREATE]);
  Exec('CREATE TABLE t (id INTEGER PRIMARY KEY, v TEXT, n INTEGER UNIQUE, ' +
    'b BLOB);');
end;

procedure TQueryRegressionTestCase.TearDown;
begin
  FreeAndNil(FDatabase);
  inherited TearDown;
end;

procedure TQueryRegressionTestCase.Exec (ASQL : String);
var
  Query : TSQLite3Query;
begin
  Query := FDatabase.Query(ASQL);
  try
    Query.Run;
  finally
    Query.Free;
  end;
end;

function TQueryRegressionTestCase.SelectText (ASQL : String) : String;
var
  Query : TSQLite3Query;
begin
  Query := FDatabase.Query(ASQL);
  try
    Result := Query.Run.FirstRow.Row.GetStringValue(0);
  finally
    Query.Free;
  end;
end;

function TQueryRegressionTestCase.SelectInt (ASQL : String) : Int64;
var
  Query : TSQLite3Query;
begin
  Query := FDatabase.Query(ASQL);
  try
    Result := Query.Run.FirstRow.Row.GetInt64Value(0);
  finally
    Query.Free;
  end;
end;

procedure TQueryRegressionTestCase.BindEmptyString_StoresEmptyText;
begin
  FDatabase.Query('INSERT INTO t (v) VALUES (?);').Bind(1, '').Run;
  AssertEquals('text', SelectText('SELECT typeof(v) FROM t;'));
  AssertEquals(0, FDatabase.Errors.Count);
end;

procedure TQueryRegressionTestCase.BindString_RebindManyTimes_HeapDoesNotGrow;
var
  Query : TSQLite3Query;
  i : Integer;
  HeapUsed : PtrUInt;
begin
  Query := FDatabase.Query('SELECT ?;');
  try
    for i := 1 to 10 do
    begin
      Query.Reset;
      AssertEquals('value ' + IntToStr(i), Query.Bind(1, 'value ' + 
        IntToStr(i)).Run.FirstRow.Row.GetStringValue(0));
    end;

    HeapUsed := GetFPCHeapStatus.CurrHeapUsed;
    for i := 1 to 1000 do
    begin
      Query.Reset;
      Query.Bind(1, 'value ' + IntToStr(i)).Run;
    end;
    AssertEquals(0, PtrInt(GetFPCHeapStatus.CurrHeapUsed) - PtrInt(HeapUsed));
    AssertEquals('value 1000', Query.Run.FirstRow.Row.GetStringValue(0));
    AssertEquals(0, FDatabase.Errors.Count);
  finally
    Query.Free;
  end;
end;

procedure TQueryRegressionTestCase.Utf8Text_RoundTrips;
const
  Value = 'Привіт, світ ✓ ñ';
begin
  FDatabase.Query('INSERT INTO t (v) VALUES (?);').Bind(1, Value).Run;
  AssertEquals(Value, SelectText('SELECT v FROM t;'));
  AssertEquals(29, SelectInt('SELECT length(CAST(v AS BLOB)) FROM t;'));
  AssertEquals(Value, SelectText('SELECT v FROM t WHERE v = ''' + Value + 
    ''';'));
end;

procedure TQueryRegressionTestCase.StepError_IsReported;
begin
  Exec('INSERT INTO t (n) VALUES (1);');
  AssertEquals(0, FDatabase.Errors.Count);
  Exec('INSERT INTO t (n) VALUES (1);');
  AssertTrue(FDatabase.Errors.Count > 0);
end;

procedure TQueryRegressionTestCase.PrepareError_IsReported;
var
  Query : TSQLite3Query;
begin
  Query := FDatabase.Query('SELECT FROM WHERE;');
  AssertTrue(FDatabase.Errors.Count > 0);
  AssertFalse(Query.Run.FirstRow.HasRow);
  Query.Free;
end;

procedure TQueryRegressionTestCase.RunTwice_ReusesResultAndRestarts;
var
  Query : TSQLite3Query;
  Res : TSQLite3Result;
  Row : TSQLite3ResultRow;
  Counter, Pass : Integer;
begin
  Exec('INSERT INTO t (n) VALUES (1), (2), (3);');
  Query := FDatabase.Query('SELECT n FROM t ORDER BY n;');
  try
    Res := Query.Run;
    for Pass := 1 to 2 do
    begin
      AssertTrue(Res = Query.Run);
      Counter := 0;
      for Row in Res do
      begin
        Inc(Counter);
        AssertEquals(Counter, Row.GetIntegerValue('n'));
      end;
      AssertEquals(3, Counter);
    end;
  finally
    Query.Free;
  end;
  AssertEquals(0, FDatabase.Errors.Count);
end;

procedure TQueryRegressionTestCase.HasRowTwice_DoesNotSkipRows;
var
  Iterator : TSQLite3Result.TRowIterator;
  Counter : Integer;
begin
  Exec('INSERT INTO t (n) VALUES (1), (2), (3);');
  Iterator := FDatabase.Query('SELECT n FROM t ORDER BY n;').Run.FirstRow;
  Counter := 0;
  while Iterator.HasRow and Iterator.HasRow do
  begin
    Inc(Counter);
    AssertEquals(Counter, Iterator.Row.GetIntegerValue(0));
  end;
  AssertEquals(3, Counter);
end;

procedure TQueryRegressionTestCase.NextRow_WalksAllRows;
var
  Iterator : TSQLite3Result.TRowIterator;
  Sum : Integer;
begin
  Exec('INSERT INTO t (n) VALUES (1), (2), (3);');
  Iterator := FDatabase.Query('SELECT n FROM t ORDER BY n;').Run.FirstRow;
  Sum := 0;
  while Iterator.HasRow do
  begin
    Sum := Sum + Iterator.Row.GetIntegerValue(0);
    AssertTrue(Iterator.NextRow = Iterator);
  end;
  AssertEquals(6, Sum);
end;

procedure TQueryRegressionTestCase.NullText_ReturnsEmptyString;
var
  Row : TSQLite3ResultRow;
begin
  Exec('INSERT INTO t (v) VALUES (NULL);');
  Row := FDatabase.Query('SELECT v FROM t;').Run.FirstRow.Row;
  AssertTrue(Row.IsNull('v'));
  AssertEquals('', Row.GetStringValue('v'));
end;

procedure TQueryRegressionTestCase.UnknownColumn_ReportsError;
var
  Row : TSQLite3ResultRow;
begin
  Exec('INSERT INTO t (n) VALUES (7);');
  Row := FDatabase.Query('SELECT n FROM t;').Run.FirstRow.Row;
  AssertEquals(7, Row.GetIntegerValue('N'));
  AssertEquals(0, FDatabase.Errors.Count);
  AssertEquals(0, Row.GetIntegerValue('missing'));
  AssertEquals(1, FDatabase.Errors.Count);
end;

procedure TQueryRegressionTestCase.Int64_RoundTrips;
const
  Value : Int64 = 9000000000123;
begin
  FDatabase.Query('INSERT INTO t (n) VALUES (?);').Bind(1, Value).Run;
  AssertTrue(SelectInt('SELECT n FROM t;') = Value);
  AssertTrue(FDatabase.LastInsertID = 1);
end;

procedure TQueryRegressionTestCase.BlobRange_CopiesData;
var
  Data : array[0..9] of Byte;
  i : Integer;
  Blob : TSQLite3ResultRow.TBlobBuffer;
  Bytes : TByteArray;
begin
  for i := 0 to High(Data) do
    Data[i] := i * 10;
  FDatabase.Query('INSERT INTO t (b) VALUES (?);').BindBlob(1, @Data[0], 
    Length(Data)).Run;
  Blob := FDatabase.Query('SELECT b FROM t;').Run.FirstRow.Row
    .GetBlobValue('b');
  AssertEquals(10, Blob.GetBufferDataSize);

  Bytes := Blob.GetBufferBytesRange(3, 4);
  AssertEquals(4, Length(Bytes));
  for i := 0 to 3 do
    AssertEquals((i + 3) * 10, Bytes[i]);

  AssertEquals(10, Length(Blob.GetBufferBytesRange(0, 10)));
  AssertTrue(Blob.GetBufferBytesRange(8, 3) = nil);
  AssertTrue(Blob.GetBufferBytesRange(-1, 2) = nil);
  AssertTrue(Blob.GetBufferBytesRange(0, 0) = nil);
end;

procedure TQueryRegressionTestCase.BlobByte_OutOfRange_ReturnsZero;
var
  Data : array[0..3] of Byte;
  Blob : TSQLite3ResultRow.TBlobBuffer;
begin
  FillChar(Data, SizeOf(Data), $EE);
  FDatabase.Query('INSERT INTO t (b) VALUES (?);').BindBlob(1, @Data[0], 
    Length(Data)).Run;
  Blob := FDatabase.Query('SELECT b FROM t;').Run.FirstRow.Row
    .GetBlobValue(0);
  AssertEquals($EE, Blob.GetBufferByte(3));
  AssertEquals(0, Blob.GetBufferByte(4));
  AssertEquals(0, Blob.GetBufferByte(-1));
end;

procedure TQueryRegressionTestCase.FreeChildrenBeforeOwner_NoDoubleFree;
var
  Query : TSQLite3Query;
  Res : TSQLite3Result;
  Iterator : TSQLite3Result.TRowIterator;
  Row : TSQLite3ResultRow;
begin
  Exec('INSERT INTO t (n) VALUES (1), (2);');
  Query := FDatabase.Query('SELECT n FROM t ORDER BY n;');
  Res := Query.Run;
  Iterator := Res.FirstRow;
  Row := Iterator.Row;
  Row.GetBlobValue(0).Free;
  Row.Free;
  AssertEquals(1, Iterator.Row.GetIntegerValue(0));
  Iterator.Free;
  AssertEquals(1, Res.FirstRow.Row.GetIntegerValue(0));
  Res.Free;
  AssertEquals(1, Query.Run.FirstRow.Row.GetIntegerValue(0));
  FDatabase.Query('SELECT 1;');
end;

procedure TQueryRegressionTestCase.TransientDestructor_IsCalled;
var
  Calls : Integer;
  Query : TSQLite3Query;
  Statement : psqlite3_stmt;
begin
  Calls := 0;
  AssertEquals(SQLITE_OK, sqlite3_prepare_v2(FDatabase.Handle, 'SELECT ?;',
    -1, @Statement, nil));
  AssertEquals(SQLITE_OK, sqlite3_bind_blob(Statement, 1, @Calls, 
    SizeOf(Calls), @TransientDestructorCallback));
  AssertEquals(SQLITE_OK, sqlite3_finalize(Statement));
  AssertEquals(1, Calls);

  Query := FDatabase.Query('SELECT ?;');
  try
    AssertEquals('kept', Query.Bind(1, Copy('kept value', 1, 4)).Run.FirstRow
      .Row.GetStringValue(0));
  finally
    Query.Free;
  end;
end;

{ TBuilderRegressionTestCase }

procedure TBuilderRegressionTestCase.SetUp;
begin
  inherited SetUp;
  FBuilder := TSQLite3Builder.Create(MemoryDatabase,
    [TSQLite3Builder.TConnectFlag.SQLITE_OPEN_CREATE]);
  FSchema := TSQLite3Schema.Create;
  FSchema.Id.Integer('n').Text('txt').Blob('data');
  FBuilder.Table('t').New(FSchema);
end;

procedure TBuilderRegressionTestCase.TearDown;
begin
  FreeAndNil(FBuilder);
  FreeAndNil(FSchema);
  inherited TearDown;
end;

function TBuilderRegressionTestCase.Count (ATable : String) : Integer;
begin
  Result := FBuilder.Table(ATable).Select.Field('count(*)').Get.FirstRow.Row
    .GetIntegerValue(0);
end;

procedure TBuilderRegressionTestCase.Table_SameName_ReturnsSameObject;
begin
  AssertTrue(FBuilder.Table('t') = FBuilder.Table('t'));
  AssertTrue(FBuilder.Table('t') <> FBuilder.Table('other'));
end;

procedure TBuilderRegressionTestCase.Table_FreedEarly_IsRecreated;
var
  Table : TSQLite3Table;
begin
  Table := FBuilder.Table('t');
  Table.Insert.Value('n', 1).Get;
  Table.Free;
  AssertTrue(FBuilder.Table('t').Exists);
  AssertEquals(1, Count('t'));
end;

procedure TBuilderRegressionTestCase.Drop_RemovesTable;
begin
  FBuilder.Table('t').Drop;
  AssertFalse(FBuilder.Table('t').Exists);
  AssertEquals(0, FBuilder.Errors.Count);
end;

procedure TBuilderRegressionTestCase.DropIfExists_RemovesTable;
begin
  FBuilder.Table('t').DropIfExists;
  FBuilder.Table('t').DropIfExists;
  AssertFalse(FBuilder.Table('t').Exists);
  AssertEquals(0, FBuilder.Errors.Count);
end;

procedure TBuilderRegressionTestCase.Rename_RenamesTable;
begin
  FBuilder.Table('t').Rename('t2');
  AssertTrue(FBuilder.Table('t2').Exists);
  AssertFalse(FBuilder.Table('t').Exists);
  AssertEquals(0, FBuilder.Errors.Count);
end;

procedure TBuilderRegressionTestCase.CheckSchema_MissingColumn_ReturnsFalse;
var
  Schema : TSQLite3Schema;
begin
  AssertTrue(FBuilder.Table('t').CheckSchema(FSchema));
  Schema := TSQLite3Schema.Create;
  try
    Schema.Id.Integer('n').Text('txt').Blob('data').Float('extra');
    AssertFalse(FBuilder.Table('t').CheckSchema(Schema));
  finally
    Schema.Free;
  end;
end;

procedure TBuilderRegressionTestCase.CheckSchema_ExtraColumn_ReturnsFalse;
var
  Schema : TSQLite3Schema;
begin
  Schema := TSQLite3Schema.Create;
  try
    Schema.Id.Integer('n').Text('txt');
    AssertFalse(FBuilder.Table('t').CheckSchema(Schema));
  finally
    Schema.Free;
  end;
end;

procedure TBuilderRegressionTestCase.InsertStream_StoresContent;
var
  Stream : TStringStream;
  Blob : TSQLite3ResultRow.TBlobBuffer;
begin
  Stream := TStringStream.Create('stream content');
  try
    Stream.Position := Stream.Size;
    AssertEquals(1, FBuilder.Table('t').Insert.Value('data', Stream).Get);
  finally
    Stream.Free;
  end;

  Blob := FBuilder.Table('t').Select.Field('data').Get.FirstRow.Row
    .GetBlobValue(0);
  AssertEquals(14, Blob.GetBufferDataSize);
  AssertEquals(Ord('s'), Blob.GetBufferByte(0));
  AssertEquals(Ord('t'), Blob.GetBufferByte(13));
end;

procedure TBuilderRegressionTestCase.InsertRowStream_StoresContent;
var
  Stream : TStringStream;
  Row : TSQLite3ResultRow;
begin
  Stream := TStringStream.Create('abc');
  try
    AssertEquals(2, FBuilder.Table('t').Insert
      .Column('n', SQLITE_INTEGER)
      .Column('data', SQLITE_BLOB)
      .Row.Value(1).Value(Stream)
      .Row.Value(2).Value(Stream)
      .Get);
  finally
    Stream.Free;
  end;

  for Row in FBuilder.Table('t').Select.All.Get do
  begin
    AssertEquals(3, Row.GetBlobValue('data').GetBufferDataSize);
    AssertEquals(Ord('c'), Row.GetBlobValue('data').GetBufferByte(2));
  end;
end;

procedure TBuilderRegressionTestCase.UpdateStream_StoresContent;
var
  Stream : TStringStream;
  Blob : TSQLite3ResultRow.TBlobBuffer;
begin
  FBuilder.Table('t').Insert.Value('n', 5).Get;
  Stream := TStringStream.Create('updated');
  try
    AssertEquals(1, FBuilder.Table('t').Update.Value('data', Stream)
      .Where('n', 5).Get);
  finally
    Stream.Free;
  end;

  Blob := FBuilder.Table('t').Select.Field('data').Get.FirstRow.Row
    .GetBlobValue(0);
  AssertEquals(7, Blob.GetBufferDataSize);
  AssertEquals(Ord('u'), Blob.GetBufferByte(0));
end;

procedure TBuilderRegressionTestCase.InsertRow_TooManyValues_Raises;
var
  Insert : TSQLite3Insert;
begin
  Insert := FBuilder.Table('t').Insert.Column('n', SQLITE_INTEGER)
    .Row.Value(1).Value(2);
  try
    Insert.Get;
    Fail('EMistmatchColumnType expected');
  except
    on EMistmatchColumnType do ;
  end;
  AssertEquals(0, Count('t'));
end;

procedure TBuilderRegressionTestCase.InsertRow_TooFewValues_Raises;
var
  Insert : TSQLite3Insert;
begin
  Insert := FBuilder.Table('t').Insert.Column('n', SQLITE_INTEGER)
    .Column('txt', SQLITE_TEXT).Row.Value(1);
  try
    Insert.Get;
    Fail('EMistmatchColumnType expected');
  except
    on EMistmatchColumnType do ;
  end;
  AssertEquals(0, Count('t'));
end;

procedure TBuilderRegressionTestCase.InsertEmpty_ReturnsZero;
begin
  AssertEquals(0, FBuilder.Table('t').Insert.Get);
  AssertEquals(0, FBuilder.Table('t').Update.Get);
  AssertEquals(0, FBuilder.Errors.Count);
end;

procedure TBuilderRegressionTestCase.OrWhere_UsesOr;
begin
  FBuilder.Table('t').Insert.Column('n', SQLITE_INTEGER)
    .Row.Value(1).Row.Value(2).Row.Value(3).Get;
  AssertEquals(2, FBuilder.Table('t').Select.Field('count(*)')
    .Where('n', 1).OrWhere('n', 3).Get.FirstRow.Row.GetIntegerValue(0));
  AssertEquals(1, FBuilder.Table('t').Delete.Where('n', 1).AndWhere('n', 1)
    .OrWhere('n', 99).Get);
  AssertEquals(2, FBuilder.Table('t').Update.Value('txt', 'x').Where('n', 2)
    .OrWhere('n', 3).Get);
end;

procedure TBuilderRegressionTestCase.OffsetWithoutLimit_SkipsRows;
var
  Row : TSQLite3ResultRow;
  Values : String;
begin
  FBuilder.Table('t').Insert.Column('n', SQLITE_INTEGER)
    .Row.Value(1).Row.Value(2).Row.Value(3).Get;
  Values := '';
  for Row in FBuilder.Table('t').Select.Field('n').OrderBy('n',
    TSQLite3Select.TOrderByType.ORDER_ASC).Offset(1).Get do
    Values := Values + IntToStr(Row.GetIntegerValue(0));
  AssertEquals('23', Values);
  AssertEquals(0, FBuilder.Errors.Count);
end;

procedure TBuilderRegressionTestCase.NamedTransaction_Commit_Commits;
begin
  FBuilder.BeginTransaction(TSQLite3Builder.TTransactionType.IMMEDIATE, 'sp');
  FBuilder.Table('t').Insert.Value('n', 1).Get;
  FBuilder.EndTransaction('sp');
  AssertEquals(0, FBuilder.Errors.Count);
  FBuilder.BeginTransaction;
  FBuilder.RollbackTransaction;
  AssertEquals(1, Count('t'));
  AssertEquals(0, FBuilder.Errors.Count);
end;

procedure TBuilderRegressionTestCase.NamedTransaction_Rollback_EndsTransaction;
begin
  FBuilder.BeginTransaction(TSQLite3Builder.TTransactionType.DEFERRED, 'sp');
  FBuilder.Table('t').Insert.Value('n', 1).Get;
  FBuilder.RollbackTransaction('sp');
  AssertEquals(0, Count('t'));
  FBuilder.BeginTransaction;
  FBuilder.EndTransaction;
  AssertEquals(0, FBuilder.Errors.Count);
end;

procedure TBuilderRegressionTestCase.SelectNested_ResultsIndependent;
var
  Outer, Inner : TSQLite3ResultRow;
  Pairs : Integer;
begin
  FBuilder.Table('t').Insert.Column('n', SQLITE_INTEGER)
    .Row.Value(1).Row.Value(2).Get;
  Pairs := 0;
  for Outer in FBuilder.Table('t').Select.Field('n').Get do
    for Inner in FBuilder.Table('t').Select.Field('n').Get do
    begin
      AssertTrue(Outer <> Inner);
      Inc(Pairs);
    end;
  AssertEquals(4, Pairs);
end;

initialization
  RegisterTest('Regressions', TQueryRegressionTestCase
    {$IFNDEF FPC}.Suite{$ENDIF});
  RegisterTest('Regressions', TBuilderRegressionTestCase
    {$IFNDEF FPC}.Suite{$ENDIF});
end.
