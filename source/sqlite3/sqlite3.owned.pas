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
unit sqlite3.owned;

{$IFDEF FPC}
  {$mode objfpc}{$H+}
{$ENDIF}
{$IFOPT D+}
  {$DEFINE DEBUG}
{$ENDIF}

interface

uses
  Classes;

type
  { Base class for objects created by another library object. An owned object
    is freed together with its owner unless it was freed before. }
  TSQLite3Owned = class
  public
    constructor Create (AOwner : TSQLite3Owned);
    destructor Destroy; override;
  protected
    { Free all objects owned by this object. }
    procedure FreeChildren;
    function ChildCount : Integer;
    function GetChild (AIndex : Integer) : TSQLite3Owned;
  private
    FOwner : TSQLite3Owned;
    { Most objects own one child at most, it is kept out of the list to avoid 
      the list allocation. }
    FFirstChild : TSQLite3Owned;
    FChildren : TList;
    procedure AddChild (AChild : TSQLite3Owned);
    procedure RemoveChild (AChild : TSQLite3Owned);
  end;

implementation

{ TSQLite3Owned }

constructor TSQLite3Owned.Create (AOwner : TSQLite3Owned);
begin
  inherited Create;
  FFirstChild := nil;
  FChildren := nil;
  FOwner := AOwner;
  if FOwner <> nil then
    FOwner.AddChild(Self);
end;

destructor TSQLite3Owned.Destroy;
begin
  FreeChildren;
  FChildren.Free;
  if FOwner <> nil then
    FOwner.RemoveChild(Self);
  inherited Destroy;
end;

procedure TSQLite3Owned.AddChild (AChild : TSQLite3Owned);
begin
  if FFirstChild = nil then
  begin
    FFirstChild := AChild;
    Exit;
  end;

  if FChildren = nil then
    FChildren := TList.Create;
  FChildren.Add(AChild);
end;

procedure TSQLite3Owned.RemoveChild (AChild : TSQLite3Owned);
var
  i : Integer;
begin
  if FFirstChild = AChild then
  begin
    FFirstChild := nil;
    if (FChildren <> nil) and (FChildren.Count > 0) then
    begin
      FFirstChild := TSQLite3Owned(FChildren[FChildren.Count - 1]);
      FChildren.Delete(FChildren.Count - 1);
    end;
    Exit;
  end;

  if FChildren = nil then
    Exit;

  for i := FChildren.Count - 1 downto 0 do
  begin
    if FChildren[i] = Pointer(AChild) then
    begin
      FChildren.Delete(i);
      Exit;
    end;
  end;
end;

procedure TSQLite3Owned.FreeChildren;
var
  Child : TSQLite3Owned;
begin
  while FFirstChild <> nil do
  begin
    if (FChildren <> nil) and (FChildren.Count > 0) then
    begin
      Child := TSQLite3Owned(FChildren[FChildren.Count - 1]);
      FChildren.Delete(FChildren.Count - 1);
    end else
    begin
      Child := FFirstChild;
      FFirstChild := nil;
    end;

    Child.FOwner := nil;
    Child.Free;
  end;
end;

function TSQLite3Owned.ChildCount : Integer;
begin
  if FFirstChild = nil then
    Exit(0);

  Result := 1;
  if FChildren <> nil then
    Inc(Result, FChildren.Count);
end;

function TSQLite3Owned.GetChild (AIndex : Integer) : TSQLite3Owned;
begin
  if AIndex = 0 then
    Exit(FFirstChild);
  Result := TSQLite3Owned(FChildren[AIndex - 1]);
end;

end.
