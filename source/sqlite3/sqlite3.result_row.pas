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
unit sqlite3.result_row; 

{$IFDEF FPC}
  {$mode objfpc}{$H+}
{$ENDIF}
{$IFOPT D+}
  {$DEFINE DEBUG}
{$ENDIF}

interface

uses
  SysUtils, libpassqlite, sqlite3.errors_stack, sqlite3.owned,
  sqlite3.text;

type
  { Fundamental database column datatypes. }
  TDataType = (
    SQLITE_INTEGER                       = Longint(libpassqlite.SQLITE_INTEGER),
    SQLITE_FLOAT                         = Longint(libpassqlite.SQLITE_FLOAT),
    SQLITE_BLOB                          = Longint(libpassqlite.SQLITE_BLOB),
    SQLITE_NULL                          = Longint(libpassqlite.SQLITE_NULL),
    SQLITE_TEXT                          = Longint(libpassqlite.SQLITE3_TEXT)
  {%H-});

  TByteArray = array of Byte;

  { SQLite3 database query result collection row. }
  TSQLite3ResultRow = class(TSQLite3Owned)
  public
    type
      { Blob data wrapper. The buffer is owned by the row and points to SQLite 
        memory, it is valid only until the iterator moves to the next row. }
      TBlobBuffer = class(TSQLite3Owned)
      public
        { Returns the length of the valid data in the buffer. }
        function GetBufferDataSize : Int64;

        { Return a pointer to the data in the buffer. }
        function GetBufferData : Pointer;

        { Return concrete data byte. }
        function GetBufferByte (AOffset : Int64) : Byte;

        { Return buffer bytes range. }
        function GetBufferBytesRange (AOffset : Int64; ASize : Int64) : 
          TByteArray;

        { Returns true if the buffer contains no data. }
        function IsEmpty : Boolean;
      protected
        constructor Create(const APtr : Pointer; ASize : Int64; AOwner :
          TSQLite3Owned);
      protected
        FPtr : Pointer;
        FSize : Int64;
      end;
  public
    constructor Create (AErrorsStack : PSQL3LiteErrorsStack; AStatementHandle :
      psqlite3_stmt; AOwner : TSQLite3Owned = nil);

    { Return the number of columns in the result set. }
    function ColumnCount : Integer;

    { Return the name assigned to a particular column in the result set. }
    function ColumnName (AIndex : Integer) : String;

    { Returns the datatype for the initial data type of the result column. }
    function ColumnType (AIndex : Integer) : TDataType;

    { Return information about a single column of the current result row of a 
      query. }
    function GetDoubleValue (AColumnIndex : Integer) : Double; overload;
    function GetIntegerValue (AColumnIndex : Integer) : Integer; overload;
    function GetInt64Value (AColumnIndex : Integer) : Int64; overload;
    function GetStringValue (AColumnIndex : Integer) : String; overload;
    function GetBlobValue (AColumnIndex : Integer) : TBlobBuffer; overload;

    { Return information about a single column of the current result row of a 
      query by column name. }
    function GetDoubleValue (AColumnName : String) : Double; overload;
    function GetIntegerValue (AColumnName : String) : Integer; overload;
    function GetInt64Value (AColumnName : String) : Int64; overload;
    function GetStringValue (AColumnName : String) : String; overload;
    function GetBlobValue (AColumnName : String) : TBlobBuffer; overload;

    { Check if column values is null. }
    function IsNull (AColumnIndex : Integer) : Boolean; overload;
    function IsNull (AColumnName : String) : Boolean; overload;

    { Free blob buffers that point to the current row data. }
    procedure Invalidate;
  private
    function GetColumnIndex (AColumnName : String) : Integer;
    function GetBlob (AColumnIndex : Integer) : TBlobBuffer;
  private
    FErrorsStack : PSQL3LiteErrorsStack;
    FStatementHandle : psqlite3_stmt;
    FColumns : array of String;
    FColumnsLoaded : Boolean;
  end;

implementation

{ TSQLite3ResultRow.TBlobBuffer }

constructor TSQLite3ResultRow.TBlobBuffer.Create (const APtr : Pointer; ASize : 
  Int64; AOwner : TSQLite3Owned);
begin
  inherited Create(AOwner);
  FPtr := APtr;
  FSize := ASize;
end;

function TSQLite3ResultRow.TBlobBuffer.GetBufferDataSize : Int64;
begin
  Result := FSize;
end;

function TSQLite3ResultRow.TBlobBuffer.GetBufferData : Pointer;
begin
  Result := FPtr;
end;

function TSQLite3ResultRow.TBlobBuffer.IsEmpty : Boolean;
begin
  Result := FSize = 0;
end;

function TSQLite3ResultRow.TBlobBuffer.GetBufferByte (AOffset : Int64) : Byte;
begin
  if (AOffset < 0) or (AOffset >= FSize) then
    Exit($0);

  Result := PByte(NativeUInt(FPtr) + NativeUInt(AOffset))^;
end;

function TSQLite3ResultRow.TBlobBuffer.GetBufferBytesRange (AOffset : Int64; 
  ASize : Int64) : TByteArray;
begin
  if (AOffset < 0) or (ASize <= 0) or (AOffset + ASize > FSize) then
    Exit(nil);

  SetLength(Result, ASize);
  Move(PByte(NativeUInt(FPtr) + NativeUInt(AOffset))^, Result[0], ASize);
end;

{ TSQLite3ResultRow }

constructor TSQLite3ResultRow.Create(AErrorsStack : PSQL3LiteErrorsStack;
  AStatementHandle : psqlite3_stmt; AOwner : TSQLite3Owned);
begin
  inherited Create(AOwner);
  FErrorsStack := AErrorsStack;
  FStatementHandle := AStatementHandle;
  FColumnsLoaded := False;
end; 

procedure TSQLite3ResultRow.Invalidate;
begin
  FreeChildren;
end;

function TSQLite3ResultRow.ColumnCount : Integer;
begin
  Result := sqlite3_column_count(FStatementHandle);
end;

function TSQLite3ResultRow.ColumnName (AIndex : Integer) : String;
var
  Name : PAnsiChar;
begin
  Name := sqlite3_column_name(FStatementHandle, AIndex);
  if Name = nil then
    Exit('');
  Result := FromSQLiteText(Name, StrLen(Name));
end;

function TSQLite3ResultRow.ColumnType (AIndex : Integer) : TDataType;
begin
  Result := TDataType(sqlite3_column_type(FStatementHandle, AIndex));
end;

function TSQLite3ResultRow.GetDoubleValue (AColumnIndex : Integer) : Double;
begin
  Result := sqlite3_column_double(FStatementHandle, AColumnIndex);
end;

function TSQLite3ResultRow.GetDoubleValue (AColumnName : String) : Double;
begin
  Result := GetDoubleValue(GetColumnIndex(AColumnName));
end; 

function TSQLite3ResultRow.GetIntegerValue (AColumnIndex : Integer) : Integer;
begin
  Result := sqlite3_column_int(FStatementHandle, AColumnIndex);
end;

function TSQLite3ResultRow.GetIntegerValue (AColumnName : String) : Integer;
begin
  Result := GetIntegerValue(GetColumnIndex(AColumnName));
end;

function TSQLite3ResultRow.GetInt64Value (AColumnIndex : Integer) : Int64;
begin
  Result := sqlite3_column_int64(FStatementHandle, AColumnIndex);
end;

function TSQLite3ResultRow.GetInt64Value (AColumnName : String) : Int64;
begin
  Result := GetInt64Value(GetColumnIndex(AColumnName));
end;

function TSQLite3ResultRow.GetStringValue (AColumnIndex : Integer) : String;
var
  Text : PAnsiChar;
begin
  Text := PAnsiChar(sqlite3_column_text(FStatementHandle, AColumnIndex));
  Result := FromSQLiteText(Text, sqlite3_column_bytes(FStatementHandle,
    AColumnIndex));
end;

function TSQLite3ResultRow.GetStringValue (AColumnName : String) : String;
begin
  Result := GetStringValue(GetColumnIndex(AColumnName));
end;

function TSQLite3ResultRow.GetBlob (AColumnIndex : Integer) : TBlobBuffer;
var
  Data : Pointer;
begin
  Data := sqlite3_column_blob(FStatementHandle, AColumnIndex);
  Result := TBlobBuffer.Create(Data, sqlite3_column_bytes(FStatementHandle,
    AColumnIndex), Self);
end;

function TSQLite3ResultRow.GetBlobValue (AColumnIndex : Integer) : TBlobBuffer;
begin
  Result := GetBlob(AColumnIndex);
end;

function TSQLite3ResultRow.GetBlobValue (AColumnName : String) : TBlobBuffer;
begin
  Result := GetBlob(GetColumnIndex(AColumnName));
end;

function TSQLite3ResultRow.IsNull (AColumnIndex : Integer) : Boolean;
begin
  Result := (ColumnType(AColumnIndex) = SQLITE_NULL);
end;

function TSQLite3ResultRow.IsNull (AColumnName : String) : Boolean;
begin
  Result := IsNull(GetColumnIndex(AColumnName));
end;

function TSQLite3ResultRow.GetColumnIndex (AColumnName : String) : Integer;
var
  i : Integer;
begin
  if not FColumnsLoaded then
  begin
    SetLength(FColumns, ColumnCount);
    for i := 0 to High(FColumns) do
      FColumns[i] := ColumnName(i);
    FColumnsLoaded := True;
  end;

  for i := 0 to High(FColumns) do
    if FColumns[i] = AColumnName then
      Exit(i);

  for i := 0 to High(FColumns) do
    if AnsiCompareText(FColumns[i], AColumnName) = 0 then
      Exit(i);

  FErrorsStack^.Push(SQLITE_RANGE);
  Result := -1;
end;

end.
