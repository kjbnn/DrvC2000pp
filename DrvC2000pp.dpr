program DrvC2000pp;

uses
  Forms,
  mMain in 'mMain.pas' {aMain},
  cAppKsb in '..\Ksb\cAppKsb.pas',
  connection in '..\Ksb\connection.pas',
  SharedBuffer in '..\Ksb\SharedBuffer.pas',
  cBuilderAppKsb in '..\Ksb\cBuilderAppKsb.pas',
  constants in '..\Ksb\constants.pas',
  cMainKsb in '..\Ksb\CMAINKSB.pas' {aMainKsb},
  Comm in 'Comm.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TaMain, aMain);
  Application.Run;
end.
