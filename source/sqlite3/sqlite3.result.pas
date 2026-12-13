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
unit sqlite3.result; 

{$IFDEF FPC}
  {$mode objfpc}{$H+}
{$ENDIF}
{$IFOPT D+}
  {$DEFINE DEBUG}
{$ENDIF}

interface

uses
  libpassqlite, sqlite3.errors_stack, sqlite3.result_row, sqlite3.owned;

type
  { SQLite3 database query result collection. }
  TSQLite3Result = class(TSQLite3Owned)
  public
    type
      { TSQLite3Result row iterator. }
      TRowIterator = class(TSQLite3Owned)
      public
        constructor Create (AErrorsStack : PSQL3LiteErrorsStack; 
          AStatementHandle : psqlite3_stmt; AResCode : Integer; AOwner :
          TSQLite3Owned = nil);

        { Return true if iterator has correct row. }
        function HasRow : Boolean;

        { Move to the next row and return this iterator. }
        function NextRow : TRowIterator;

        { Return True if we can move to next row. }
        function MoveNext : Boolean;

        { Return enumerator for in operator. }
        function GetEnumerator : TRowIterator;
      protected
        { Return current row. The row object is owned by the iterator and is 
          reused for every row. }
        function GetCurrent : TSQLite3ResultRow;

        procedure Restart (AResCode : Integer);
        procedure Step;
      public
        { Result row. }
        property Row : TSQLite3ResultRow read GetCurrent;

        { Current TSQLite3Result row item. }
        property Current : TSQLite3ResultRow read GetCurrent;
      private
        FErrorsStack : PSQL3LiteErrorsStack;
        FStatementHandle : psqlite3_stmt;
        FResCode : Integer;
        FConsumed : Boolean;
      end;
  public
    constructor Create (AErrorsStack : PSQL3LiteErrorsStack; AStatementHandle : 
      psqlite3_stmt; AResCode : Integer; AOwner : TSQLite3Owned = nil);

    { Retrive the first row in a result row collection. The iterator is owned 
      by the result. }
    function FirstRow : TRowIterator;

    { Return enumerator for in operator. }
    function GetEnumerator : TRowIterator;

    { Rewind result to a new statement run. }
    procedure Restart (AResCode : Integer);
  private
    FErrorsStack : PSQL3LiteErrorsStack;
    FStatementHandle : psqlite3_stmt;
    FResCode : Integer;
  end;

implementation

{ TSQLite3Result.TRowIterator }

constructor TSQLite3Result.TRowIterator.Create (AErrorsStack : 
  PSQL3LiteErrorsStack; AStatementHandle : psqlite3_stmt; AResCode : Integer;
  AOwner : TSQLite3Owned);
begin
  inherited Create(AOwner);
  FErrorsStack := AErrorsStack;
  FStatementHandle := AStatementHandle;
  Restart(AResCode);
end;

procedure TSQLite3Result.TRowIterator.Restart (AResCode : Integer);
begin
  FResCode := AResCode;
  FConsumed := False;
end;

procedure TSQLite3Result.TRowIterator.Step;
begin
  if ChildCount > 0 then
    TSQLite3ResultRow(GetChild(0)).Invalidate;

  FConsumed := False;
  if FResCode <> SQLITE_ROW then
    Exit;

  FResCode := sqlite3_step(FStatementHandle);
  FErrorsStack^.Push(FResCode);
end;

function TSQLite3Result.TRowIterator.HasRow : Boolean;
begin
  if FConsumed then
    Step;
  Result := (FResCode = SQLITE_ROW);
end;

function TSQLite3Result.TRowIterator.NextRow : TSQLite3Result.TRowIterator;
begin
  Step;
  Result := Self;
end;

function TSQLite3Result.TRowIterator.MoveNext : Boolean;
begin
  Result := HasRow;
end;

function TSQLite3Result.TRowIterator.GetEnumerator : 
  TSQLite3Result.TRowIterator;
begin
  Result := Self;
end;

function TSQLite3Result.TRowIterator.GetCurrent : TSQLite3ResultRow;
begin
  if ChildCount > 0 then
    Result := TSQLite3ResultRow(GetChild(0))
  else
    Result := TSQLite3ResultRow.Create(FErrorsStack, FStatementHandle, Self);

  FConsumed := True;
end;

{ TSQLite3Result }

constructor TSQLite3Result.Create (AErrorsStack : PSQL3LiteErrorsStack; 
  AStatementHandle : psqlite3_stmt; AResCode : Integer; AOwner : 
  TSQLite3Owned);
begin
  inherited Create(AOwner);
  FErrorsStack := AErrorsStack;
  FStatementHandle := AStatementHandle;   
  FResCode := AResCode; 
end;

procedure TSQLite3Result.Restart (AResCode : Integer);
begin
  FResCode := AResCode;
  if ChildCount > 0 then
    TRowIterator(GetChild(0)).Restart(AResCode);
end;

function TSQLite3Result.FirstRow : TSQLite3Result.TRowIterator;
begin
  if ChildCount > 0 then
  begin
    Result := TRowIterator(GetChild(0));
    Result.Restart(FResCode);
  end else
    Result := TSQLite3Result.TRowIterator.Create(FErrorsStack, 
      FStatementHandle, FResCode, Self);
end;

function TSQLite3Result.GetEnumerator : TSQLite3Result.TRowIterator;
begin
  Result := TSQLite3Result.TRowIterator.Create(FErrorsStack, FStatementHandle,
    FResCode);
end;

end.
