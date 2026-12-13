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
unit sqlite3.text;

{$IFDEF FPC}
  {$mode objfpc}{$H+}
{$ENDIF}
{$IFOPT D+}
  {$DEFINE DEBUG}
{$ENDIF}

interface

uses
  SysUtils;

{ Convert string to UTF-8 encoded text for SQLite API. }
function ToSQLiteText (const AValue : String) : RawByteString;

{ Convert UTF-8 encoded text returned by SQLite API to string. }
function FromSQLiteText (AText : PAnsiChar; ALength : Integer) : String;

implementation

function ToSQLiteText (const AValue : String) : RawByteString;
{$IFDEF FPC}
{ CP_ACP code page left after the code page translation means FPC runs without 
  a widestring manager, strings are UTF-8 then. }
var
  CodePage : TSystemCodePage;
begin
  CodePage := StringCodePage(AValue);
  if CodePage = CP_ACP then
    CodePage := DefaultSystemCodePage;

  if (AValue = '') or (CodePage = CP_UTF8) or (CodePage = CP_ACP) or
     (CodePage = CP_NONE) then
    Result := AValue
  else
    Result := UTF8String(AValue);
end;
{$ELSE}
begin
  Result := UTF8Encode(AValue);
end;
{$ENDIF}

function FromSQLiteText (AText : PAnsiChar; ALength : Integer) : String;
var
  Value : UTF8String;
begin
  if (AText = nil) or (ALength <= 0) then
    Exit('');

  {$IFDEF FPC}
  if (DefaultSystemCodePage = CP_UTF8) or (DefaultSystemCodePage = CP_ACP) then
  begin
    SetString(Result, AText, ALength);
    Exit;
  end;
  {$ENDIF}

  SetString(Value, AText, ALength);
  Result := String(Value);
end;

end.
