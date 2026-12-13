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
unit sqlite3.schema;

{$IFDEF FPC}
  {$mode objfpc}{$H+}
{$ENDIF}
{$IFOPT D+}
  {$DEFINE DEBUG}
{$ENDIF}

interface

uses
  SysUtils, sqlite3.result_row, container.list, utils.functor;

type
  TSQLite3Schema = class
  public
    type
      { Table column item. }
      TColumnItem = record
        Column_Name : String;
        Column_Type : TDataType;
        
        Option_AutoIncrement : Boolean;
        Option_PrimaryKey : Boolean;
        Option_NotNull : Boolean;
        Option_Unique : Boolean;
      end;

      { Columns list. }  
      TColumnsList = {$IFDEF FPC}type specialize{$ENDIF} TList<TColumnItem,
        {$IFDEF FPC}specialize{$ENDIF} TUnsortableFunctor<TColumnItem>>;
  public
    constructor Create;
    destructor Destroy; override;

    { Create autoincrement primary key column id. }
    function Id (AColumnName : String = 'id') : TSQLite3Schema;

    { Create float column. }
    function Float (AColumnName : String) : TSQLite3Schema;

    { Create integer column. }
    function Integer (AColumnName : String) : TSQLite3Schema;

    { Create text column. }
    function Text (AColumnName : String) : TSQLite3Schema;

    { Create blob column. }
    function Blob (AColumnName : String) : TSQLite3Schema;

    { Add autoincrement to the last adding element. }
    function Autoincrement : TSQLite3Schema;

    { Add not null modifier to the last adding element. }
    function NotNull : TSQLite3Schema;

    { Add unique modifier to the last adding element. }
    function Unique : TSQLite3Schema;

    { Add primary key modifier to last adding element. }
    function PrimaryKey : TSQLite3Schema;

    { Clear columns list. }
    procedure Clear;
  private
    type
      TColumnOption = (OPTION_AUTOINCREMENT, OPTION_PRIMARYKEY, OPTION_NOTNULL,
        OPTION_UNIQUE);
    function AddColumn (AColumnName : String; AType : TDataType) : 
      TSQLite3Schema;
    function SetLastOption (AOption : TColumnOption) : TSQLite3Schema;
  private
    FColumns : TColumnsList;
  public
    { Get schema columns list. }
    property Columns : TColumnsList read FColumns;
  end;

implementation

{ TSQLite3Schema }

constructor TSQLite3Schema.Create;
begin
  FColumns := TColumnsList.Create;
end;

destructor TSQLite3Schema.Destroy;
begin
  FreeAndNil(FColumns);
  inherited Destroy;
end;

procedure TSQLite3Schema.Clear;
begin
  FColumns.Clear;
end;

function TSQLite3Schema.AddColumn (AColumnName : String; AType : TDataType) :
  TSQLite3Schema;
var
  Column : TColumnItem;
begin
  Column.Column_Name := AColumnName;
  Column.Column_Type := AType;
  Column.Option_AutoIncrement := False;
  Column.Option_PrimaryKey := False;
  Column.Option_NotNull := False;
  Column.Option_Unique := False;
  FColumns.Append(Column);
  Result := Self;
end;

function TSQLite3Schema.SetLastOption (AOption : TColumnOption) : 
  TSQLite3Schema;
var
  Iterator : TColumnsList.TIterator;
  Column : TColumnItem;
begin
  Result := Self;
  if FColumns.IsEmpty then
    Exit;

  Iterator := FColumns.LastEntry;
  try
    Column := Iterator.Value;
    case AOption of
      OPTION_AUTOINCREMENT : Column.Option_AutoIncrement := True;
      OPTION_PRIMARYKEY :    Column.Option_PrimaryKey := True;
      OPTION_NOTNULL :       Column.Option_NotNull := True;
      OPTION_UNIQUE :        Column.Option_Unique := True;
    end;
    Iterator.Value := Column;
  finally
    Iterator.Free;
  end;
end;

function TSQLite3Schema.Id (AColumnName : String) : TSQLite3Schema;
begin
  AddColumn(AColumnName, SQLITE_INTEGER);
  SetLastOption(OPTION_PRIMARYKEY);
  Result := SetLastOption(OPTION_AUTOINCREMENT);
end;

function TSQLite3Schema.Float (AColumnName : String) : TSQLite3Schema;
begin
  Result := AddColumn(AColumnName, SQLITE_FLOAT);
end;

function TSQLite3Schema.Integer (AColumnName : String) : TSQLite3Schema;
begin
  Result := AddColumn(AColumnName, SQLITE_INTEGER);
end;

function TSQLite3Schema.Text (AColumnName : String) : TSQLite3Schema;
begin
  Result := AddColumn(AColumnName, SQLITE_TEXT);
end;

function TSQLite3Schema.Blob (AColumnName : String) : TSQLite3Schema;
begin
  Result := AddColumn(AColumnName, SQLITE_BLOB);
end;

function TSQLite3Schema.Autoincrement : TSQLite3Schema;
begin
  Result := SetLastOption(OPTION_AUTOINCREMENT);
end;

function TSQLite3Schema.NotNull : TSQLite3Schema;
begin
  Result := SetLastOption(OPTION_NOTNULL);
end;

function TSQLite3Schema.Unique : TSQLite3Schema;
begin
  Result := SetLastOption(OPTION_UNIQUE);
end;

function TSQLite3Schema.PrimaryKey : TSQLite3Schema;
begin
  Result := SetLastOption(OPTION_PRIMARYKEY);
end;

end.
