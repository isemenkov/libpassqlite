program libpassqlite_testproject;

{$mode objfpc}{$H+}

uses
  Classes, consoletestrunner, rawbindings_testcase, database_testcase,
  builder_testcase, regressions_testcase;

var
  App : TTestRunner;

begin
  DefaultFormat := fPlain;
  DefaultRunAllTests := True;
  App := TTestRunner.Create(nil);
  App.Initialize;
  App.Title := 'libPasSQLite unit tests';
  App.Run;
  App.Free;
end.
