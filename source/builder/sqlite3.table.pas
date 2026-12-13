(******************************************************************************)
(*                                libPasSQLite                                *)
(*               object pascal wrapper around SQLite library                  *)
(*                                                                            *)
(* Copyright (c) 2020                                       Ivan Semenkov     *)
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
unit sqlite3.table;

{$IFDEF FPC}
  {$mode objfpc}{$H+}
{$ENDIF}
{$IFOPT D+}
  {$DEFINE DEBUG}
{$ENDIF}

interface

uses
  SysUtils, libpassqlite, sqlite3.errors_stack, sqlite3.schema, sqlite3.query,
  sqlite3.result_row, sqlite3.insert, sqlite3.select, sqlite3.update,
  sqlite3.delete, sqlite3.result, sqlite3.owned{$IFNDEF FPC}, StrUtils{$ENDIF};

type
  TSQLite3Table = class(TSQLite3Owned)
  public
    constructor Create (AErrorsStack : PSQL3LiteErrorsStack; ADBHandle : 
      ppsqlite3; ATableName : String; AOwner : TSQLite3Owned = nil);

    { Create new table. }
    procedure New (ASchema : TSQLite3Schema);
    procedure NewIfNotExists (ASchema : TSQLite3Schema);

    { Check current database table schema. }
    function CheckSchema (ASchema : TSQLite3Schema) : Boolean; 

    { Check if table exists. }
    function Exists : Boolean;

    { Check if table has column. }
    function HasColumn (AColumnName : String) : Boolean;

    { Delete table. }
    procedure Drop;
    procedure DropIfExists;

    { Rename table. }
    procedure Rename (ANewName : String);

    { Statement builders below are owned by the table and are freed with it, 
      free them earlier to release resources. }

    { Get select interface. }
    function Select : TSQLite3Select;

    { Get insert interface. }
    function Insert : TSQLite3Insert;

    { Get update interface. }
    function Update : TSQLite3Update;

    { Get delete interface. }
    function Delete : TSQLite3Delete;
  private
    procedure CreateTable (ASchema : TSQLite3Schema; AIfNotExists : Boolean);
    procedure DropTable (AIfExists : Boolean);
    procedure Execute (ASQL : String);
    function NewQuery (ASQL : String) : TSQLite3Query;
  private
    FErrorsStack : PSQL3LiteErrorsStack;
    FDBHandle : ppsqlite3;
    FTableName : String;
  public
    { Table name. }
    property Name : String read FTableName;
  end;

implementation

{ TSQLite3Table }

constructor TSQLite3Table.Create (AErrorsStack : PSQL3LiteErrorsStack; 
  ADBHandle : ppsqlite3; ATableName : String; AOwner : TSQLite3Owned);
begin
  inherited Create(AOwner);
  FErrorsStack := AErrorsStack;
  FDBHandle := ADBHandle;
  FTableName := ATableName;
end;

function TSQLite3Table.NewQuery (ASQL : String) : TSQLite3Query;
begin
  Result := TSQLite3Query.Create(FErrorsStack, FDBHandle, ASQL,
    [SQLITE_PREPARE_NORMALIZE]);
end;

procedure TSQLite3Table.Execute (ASQL : String);
var
  Query : TSQLite3Query;
begin
  Query := NewQuery(ASQL);
  try
    Query.Run;
  finally
    Query.Free;
  end;
end;

procedure TSQLite3Table.CreateTable (ASchema : TSQLite3Schema; AIfNotExists :
  Boolean);
var
  SQL : String;
  column : TSQLite3Schema.TColumnItem;
  i : Integer;
begin
  if ASchema.Columns.IsEmpty then
    Exit;

  i := 0;
  SQL := 'CREATE TABLE ';

  if AIfNotExists then
    SQL := SQL + 'IF NOT EXISTS ';

  SQL := SQL + FTableName + ' (';
  for column in ASchema.Columns do
  begin
    if i > 0 then
      SQL := SQL + ', ';

    SQL := SQL + column.Column_Name;
    case column.Column_Type of
      SQLITE_INTEGER : SQL := SQL + ' INTEGER';
      SQLITE_FLOAT   : SQL := SQL + ' REAL';
      SQLITE_BLOB    : SQL := SQL + ' BLOB';
      SQLITE_TEXT    : SQL := SQL + ' TEXT';
    end;

    if column.Option_PrimaryKey then
      SQL := SQL + ' PRIMARY KEY';

    if column.Option_PrimaryKey and column.Option_AutoIncrement then
      SQL := SQL + ' AUTOINCREMENT';

    if column.Option_NotNull then
      SQL := SQL + ' NOT NULL';

    if column.Option_Unique then
      SQL := SQL + ' UNIQUE';

    Inc(i);
  end;
  SQL := SQL + ');';

  Execute(SQL);
end;

procedure TSQLite3Table.New (ASchema : TSQLite3Schema);
begin
  CreateTable(ASchema, False);  
end;

procedure TSQLite3Table.NewIfNotExists (ASchema : TSQLite3Schema);
begin
  CreateTable(ASchema, True);
end;

function TSQLite3Table.CheckSchema (ASchema : TSQLite3Schema) : Boolean;
var
  column : TSQLite3Schema.TColumnItem;
  Query : TSQLite3Query;
  Iterator : TSQLite3Result.TRowIterator;
  Row : TSQLite3ResultRow;
  ColumnType : TDataType;
  TypeName : String;
begin
  Query := NewQuery('PRAGMA table_info(' + FTableName + ');');
  try
    Iterator := Query.Run.FirstRow;
    for column in ASchema.Columns do
    begin
      if not Iterator.HasRow then
        Exit(False);
      Row := Iterator.Row;

      if Row.GetStringValue('name') <> column.Column_Name then
        Exit(False);

      TypeName := UpperCase(Row.GetStringValue('type'));
      {$IFDEF FPC}
      case TypeName of
        'INTEGER' : ColumnType := SQLITE_INTEGER;
        'REAL'    : ColumnType := SQLITE_FLOAT;
        'TEXT'    : ColumnType := SQLITE_TEXT;
        'BLOB'    : ColumnType := SQLITE_BLOB;
      else
        ColumnType := SQLITE_NULL;
      end;
      {$ELSE}
      case IndexStr(TypeName, ['INTEGER', 'REAL', 'TEXT', 'BLOB']) of
        0 : ColumnType := SQLITE_INTEGER;
        1 : ColumnType := SQLITE_FLOAT;
        2 : ColumnType := SQLITE_TEXT;
        3 : ColumnType := SQLITE_BLOB;
      else
        ColumnType := SQLITE_NULL;
      end;
      {$ENDIF}

      if ColumnType <> column.Column_Type then
        Exit(False);

      if (Row.GetIntegerValue('pk') = 0) and column.Option_PrimaryKey then
        Exit(False);

      if (Row.GetIntegerValue('notnull') = 0) and column.Option_NotNull and
         not column.Option_PrimaryKey then
        Exit(False);
    end;

    Result := not Iterator.HasRow;
  finally
    Query.Free;
  end;
end;

function TSQLite3Table.Exists : Boolean;
var 
  Query : TSQLite3Query;
  Iterator : TSQLite3Result.TRowIterator;
begin
  Query := NewQuery('SELECT count(*) FROM sqlite_master WHERE type = ''table'' '
    + 'AND name = ?;');
  try
    Query.Bind(1, FTableName);
    Iterator := Query.Run.FirstRow;
    Result := Iterator.HasRow and (Iterator.Row.GetIntegerValue(0) > 0);
  finally
    Query.Free;
  end;
end;

function TSQLite3Table.HasColumn (AColumnName : String) : Boolean;
var
  Query : TSQLite3Query;
  Row : TSQLite3ResultRow;
begin
  Result := False;
  Query := NewQuery('PRAGMA table_info(' + FTableName + ');');
  try
    for Row in Query.Run do
    begin
      if Row.GetStringValue('name') = AColumnName then
      begin  
        Result := True;
        Break;
      end;
    end;
  finally
    Query.Free;
  end;
end;

procedure TSQLite3Table.DropTable (AIfExists : Boolean);
var
  SQL : String;
begin
  SQL := 'DROP TABLE ';

  if AIfExists then
    SQL := SQL + 'IF EXISTS ';

  Execute(SQL + FTableName + ';');
end;

procedure TSQLite3Table.Drop;
begin
  DropTable(False);
end;

procedure TSQLite3Table.DropIfExists;
begin
  DropTable(True);
end;

procedure TSQLite3Table.Rename (ANewName : String);
begin
  Execute('ALTER TABLE ' + FTableName + ' RENAME TO ' + ANewName + ';');
  FTableName := ANewName;
end;

function TSQLite3Table.Select : TSQLite3Select;
begin
  Result := TSQLite3Select.Create(FErrorsStack, FDBHandle, FTableName, Self);
end;

function TSQLite3Table.Insert : TSQLite3Insert;
begin
  Result := TSQLite3Insert.Create(FErrorsStack, FDBHandle, FTableName, Self);
end;

function TSQLite3Table.Update : TSQLite3Update;
begin
  Result := TSQLite3Update.Create(FErrorsStack, FDBHandle, FTableName, Self);
end;

function TSQLite3Table.Delete : TSQLite3Delete;
begin
  Result := TSQLite3Delete.Create(FErrorsStack, FDBHandle, FTableName, Self);
end;

end.
