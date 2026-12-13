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
unit sqlite3.insert;

{$IFDEF FPC}
  {$mode objfpc}{$H+}
{$ENDIF}
{$IFOPT D+}
  {$DEFINE DEBUG}
{$ENDIF}

interface

uses
  SysUtils, sqlite3.owned, Classes, libpassqlite, sqlite3.errors_stack,
  sqlite3.query, sqlite3.structures, sqlite3.result_row, container.memorybuffer;

type
  { Mistmach column type. }
  EMistmatchColumnType = class(Exception);

  TSQLite3Insert = class(TSQLite3Owned)
  public
    constructor Create (AErrorsStack : PSQL3LiteErrorsStack; ADBHandle :
      ppsqlite3; ATableName : String; AOwner : TSQLite3Owned = nil);
    destructor Destroy; override;

    { Add value to insert list. }
    function Value (AColumnName : String; AValue : Integer) : TSQLite3Insert; 
      overload;
    function Value (AColumnName : String; AValue : Double) : TSQLite3Insert;
      overload;
    function Value (AColumnName : String; AValue : String) : TSQLite3Insert;
      overload;
    function Value (AColumnName : String; AValue : TStream) : TSQLite3Insert;
      overload;
    function Value (AColumnName : String; AValue : TMemoryBuffer) : 
      TSQLite3Insert; overload;
    function ValueNull (AColumnName : String) : TSQLite3Insert; overload;

    { Set multiple insert column data. }
    function Column (AColumnName : String; AColumnType : TDataType) : 
      TSQLite3Insert;

    { Start new insert row. }
    function Row : TSQLite3Insert;

    { Add values to insert row. }
    function Value (AValue : Integer) : TSQLite3Insert; overload;
    function Value (AValue : Double) : TSQLite3Insert; overload;
    function Value (AValue : String) : TSQLite3Insert; overload;
    function Value (AValue : TStream) : TSQLite3Insert; overload;
    function Value (AValue : TMemoryBuffer) : TSQLite3Insert; overload;
    function ValueNull : TSQLite3Insert; overload;

    { Get result. }
    function Get : Integer;  
  private
    function AddValue (AItem : TSQLite3Structures.TValueItem) : TSQLite3Insert;
    function AddRowValue (AItem : TSQLite3Structures.TValueItem) : 
      TSQLite3Insert;
    function PrepareQuery : String;
    function PrepareMultipleQuery : String;
    procedure BindValues (AQuery : TSQLite3Query; AValues : 
      TSQLite3Structures.TValuesList; var AIndex : Integer);
  private
    FErrorsStack : PSQL3LiteErrorsStack;
    FDBHandle : ppsqlite3;
    FTableName : String;
    FValuesList : TSQLite3Structures.TValuesList;
    FColumnsList : TSQLite3Structures.TValuesList;
    FMultipleValuesList : TSQLite3Structures.TMultipleValuesList;
    FCurrentRow : TSQLite3Structures.TValuesList;
    FMemoryBuffersList : TSQLite3Structures.TMemoryBuffersList;
  end;

implementation

{ TSQLite3Insert }

constructor TSQLite3Insert.Create (AErrorsStack : PSQL3LiteErrorsStack; 
  ADBHandle : ppsqlite3; ATableName : String; AOwner : TSQLite3Owned);
begin
  inherited Create(AOwner);
  FErrorsStack := AErrorsStack;
  FDBHandle := ADBHandle;
  FTableName := ATableName;
  FValuesList := TSQLite3Structures.TValuesList.Create;
  FColumnsList := TSQLite3Structures.TValuesList.Create;
  FMultipleValuesList := TSQLite3Structures.TMultipleValuesList.Create;
  FCurrentRow := nil;
  FMemoryBuffersList := TSQLite3Structures.TMemoryBuffersList.Create;
end;

destructor TSQLite3Insert.Destroy;
var
  ValuesRow : TSQLite3Structures.TValuesList;
begin
  for ValuesRow in FMultipleValuesList do
    ValuesRow.Free;
  TSQLite3Structures.FreeBuffers(FMemoryBuffersList);

  FreeAndNil(FValuesList);
  FreeAndNil(FColumnsList);
  FreeAndNil(FMultipleValuesList);
  FreeAndNil(FMemoryBuffersList);
  inherited Destroy;
end;

function TSQLite3Insert.AddValue (AItem : TSQLite3Structures.TValueItem) :
  TSQLite3Insert;
begin
  FValuesList.Append(AItem);
  Result := Self;
end;

function TSQLite3Insert.AddRowValue (AItem : TSQLite3Structures.TValueItem) :
  TSQLite3Insert;
begin
  if FCurrentRow <> nil then
    FCurrentRow.Append(AItem);
  Result := Self;
end;

function TSQLite3Insert.Value (AColumnName : String; AValue : Integer) : 
  TSQLite3Insert;
var
  val : TSQLite3Structures.TValueItem;
begin
  val := TSQLite3Structures.NewValue(AColumnName, SQLITE_INTEGER);
  val.Value_Integer := AValue;
  Result := AddValue(val);
end;

function TSQLite3Insert.Value (AColumnName : String; AValue : Double) : 
  TSQLite3Insert;
var
  val : TSQLite3Structures.TValueItem;
begin
  val := TSQLite3Structures.NewValue(AColumnName, SQLITE_FLOAT);
  val.Value_Float := AValue;
  Result := AddValue(val);
end;

function TSQLite3Insert.Value (AColumnName : String; AValue : String) : 
  TSQLite3Insert;
var
  val : TSQLite3Structures.TValueItem;
begin
  val := TSQLite3Structures.NewValue(AColumnName, SQLITE_TEXT);
  val.Value_Text := AValue;
  Result := AddValue(val);
end;

function TSQLite3Insert.Value (AColumnName : String; AValue : TStream) : 
  TSQLite3Insert;
var
  val : TSQLite3Structures.TValueItem;
begin
  val := TSQLite3Structures.NewValue(AColumnName, SQLITE_BLOB);
  val.Value_BlobBuffer := TSQLite3Structures.StreamToBuffer(AValue);
  FMemoryBuffersList.Append(val.Value_BlobBuffer);
  Result := AddValue(val);
end;

function TSQLite3Insert.Value (AColumnName : String; AValue : TMemoryBuffer) : 
  TSQLite3Insert;
var
  val : TSQLite3Structures.TValueItem;
begin
  val := TSQLite3Structures.NewValue(AColumnName, SQLITE_BLOB);
  val.Value_BlobBuffer := AValue;
  Result := AddValue(val);
end;

function TSQLite3Insert.ValueNull (AColumnName : String) : TSQLite3Insert;
begin
  Result := AddValue(TSQLite3Structures.NewValue(AColumnName, SQLITE_NULL));
end;

function TSQLite3Insert.Column (AColumnName : String; AColumnType : 
  TDataType) : TSQLite3Insert;
begin
  FColumnsList.Append(TSQLite3Structures.NewValue(AColumnName, AColumnType));
  Result := Self;
end;

function TSQLite3Insert.Row : TSQLite3Insert;
begin
  FCurrentRow := TSQLite3Structures.TValuesList.Create;
  FMultipleValuesList.Append(FCurrentRow);
  Result := Self;
end;

function TSQLite3Insert.Value (AValue : Integer) : TSQLite3Insert;
var
  item : TSQLite3Structures.TValueItem;
begin
  item := TSQLite3Structures.NewValue('', SQLITE_INTEGER);
  item.Value_Integer := AValue;
  Result := AddRowValue(item);
end;

function TSQLite3Insert.Value (AValue : Double) : TSQLite3Insert;
var
  item : TSQLite3Structures.TValueItem;
begin
  item := TSQLite3Structures.NewValue('', SQLITE_FLOAT);
  item.Value_Float := AValue;
  Result := AddRowValue(item);
end;

function TSQLite3Insert.Value (AValue : String) : TSQLite3Insert;
var
  item : TSQLite3Structures.TValueItem;
begin
  item := TSQLite3Structures.NewValue('', SQLITE_TEXT);
  item.Value_Text := AValue;
  Result := AddRowValue(item);
end;

function TSQLite3Insert.Value (AValue : TStream) : TSQLite3Insert;
var
  item : TSQLite3Structures.TValueItem;
begin
  if FCurrentRow = nil then
    Exit(Self);

  item := TSQLite3Structures.NewValue('', SQLITE_BLOB);
  item.Value_BlobBuffer := TSQLite3Structures.StreamToBuffer(AValue);
  FMemoryBuffersList.Append(item.Value_BlobBuffer);
  Result := AddRowValue(item);
end;

function TSQLite3Insert.Value (AValue : TMemoryBuffer) : TSQLite3Insert;
var
  item : TSQLite3Structures.TValueItem;
begin
  item := TSQLite3Structures.NewValue('', SQLITE_BLOB);
  item.Value_BlobBuffer := AValue;
  Result := AddRowValue(item);
end;

function TSQLite3Insert.ValueNull : TSQLite3Insert;
begin
  Result := AddRowValue(TSQLite3Structures.NewValue('', SQLITE_NULL));
end;

function TSQLite3Insert.Get : Integer;
var
  SQL : String;
  Query : TSQLite3Query;
  Index : Integer;
  ValuesRow : TSQLite3Structures.TValuesList;
begin
  if not FValuesList.IsEmpty then
    SQL := PrepareQuery
  else
    SQL := PrepareMultipleQuery;

  if SQL = '' then
    Exit(0);

  Query := TSQLite3Query.Create(FErrorsStack, FDBHandle, SQL,
    [SQLITE_PREPARE_NORMALIZE]);
  try
    Index := 1;
    if not FValuesList.IsEmpty then
      BindValues(Query, FValuesList, Index)
    else
      for ValuesRow in FMultipleValuesList do
        BindValues(Query, ValuesRow, Index);

    Query.Run;
    Result := sqlite3_changes(FDBHandle^);
  finally
    Query.Free;
  end;
end;

function TSQLite3Insert.PrepareQuery : String;
var
  val : TSQLite3Structures.TValueItem;
  Columns, Values : String;
begin
  Columns := '';
  Values := '';
  for val in FValuesList do
  begin
    if Columns <> '' then
    begin
      Columns := Columns + ', ';
      Values := Values + ', ';
    end;
    Columns := Columns + val.Column_Name;
    Values := Values + '?';
  end;

  Result := 'INSERT INTO ' + FTableName + ' (' + Columns + ') VALUES (' +
    Values + ');';
end;

function TSQLite3Insert.PrepareMultipleQuery : String;
var
  SQL : String;
  Columns : array of TDataType;
  column_item : TSQLite3Structures.TValueItem;
  value_row : TSQLite3Structures.TValuesList;
  value_item : TSQLite3Structures.TValueItem;
  i, j : Integer;
begin
  if FColumnsList.IsEmpty or FMultipleValuesList.IsEmpty then
    Exit('');

  SetLength(Columns, 0);
  SQL := 'INSERT INTO ' + FTableName + ' (';
  for column_item in FColumnsList do
  begin
    if Length(Columns) > 0 then
      SQL := SQL + ', ';
    SQL := SQL + column_item.Column_Name;
    SetLength(Columns, Length(Columns) + 1);
    Columns[High(Columns)] := column_item.Value_Type;
  end;
  SQL := SQL + ') VALUES ';

  i := 0;
  for value_row in FMultipleValuesList do
  begin
    if i > 0 then
      SQL := SQL + ', ';

    j := 0;
    SQL := SQL + '(';
    for value_item in value_row do
    begin
      if j > High(Columns) then
        raise EMistmatchColumnType.Create('Row has more values than columns.');

      if (Columns[j] <> value_item.Value_Type) and
         (value_item.Value_Type <> SQLITE_NULL) then
        raise EMistmatchColumnType.Create('Mistmach column type.');

      if j > 0 then
        SQL := SQL + ', ';
      SQL := SQL + '?';
      Inc(j);
    end;

    if j <> Length(Columns) then
      raise EMistmatchColumnType.Create('Row has less values than columns.');

    SQL := SQL + ')';
    Inc(i);
  end;

  Result := SQL + ';';
end;

procedure TSQLite3Insert.BindValues (AQuery : TSQLite3Query; AValues :
  TSQLite3Structures.TValuesList; var AIndex : Integer);
var
  val : TSQLite3Structures.TValueItem;
begin
  for val in AValues do
  begin
    case val.Value_Type of
      SQLITE_INTEGER : AQuery.Bind(AIndex, val.Value_Integer);
      SQLITE_FLOAT :   AQuery.Bind(AIndex, val.Value_Float);
      SQLITE_TEXT :    AQuery.Bind(AIndex, val.Value_Text);
      SQLITE_BLOB :    AQuery.BindBlob(AIndex, 
        val.Value_BlobBuffer.GetBufferData,
        val.Value_BlobBuffer.GetBufferDataSize);
      SQLITE_NULL :    AQuery.Bind(AIndex);
    end;
    Inc(AIndex);
  end;
end;

end.
