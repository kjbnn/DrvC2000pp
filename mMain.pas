unit mMain;

{$DEFINE REAL}
{$DEFINE _MASTER}


interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls,  Buttons,  Spin,
  ExtCtrls, ComCtrls, Menus, xmldom, XMLIntf, msxmldom, XMLDoc,
  cMainKsb, SharedBuffer,
  SyncObjs;

const
  MAX_LOG_SIZE = 3e10;


  MB_BASE_ADR_ZONE    = 40000;
  MB_BASE_ADR_OUTKEY  = 10000;
  MB_BASE_ADR_PART    = 44096;

  MB_MAX_RELAYS       = 46144; // Максимальное количество реле
  MB_MAX_ZONES        = 46145; // Максимальное количество зон
  MB_MAX_PARTS        = 46146; // Максимальное количество разделов
  MB_MAX_ZONESTATES   = 46147; // Максимальное количество состояний зон
  MB_MAX_PARTSTATES   = 46148; // Максимальное количество состояний раздела
  MB_MAX_EVENTS       = 46149; // Максимальное количество событий
  MB_MAX_EVENTLEN     = 46150; // Максимальная длина события
  MB_HW_INFO          = 46152; // HW инфо

  MB_EVENT_IS_READED  = 46163; // Установка признака «Событие прочитано»
  MB_DATATIME         = 46165; // Время и дата
  MB_SET_ZONE_NUM     = 46176; // Установка номера зоны для запроса
  MB_SET_PART_NUM     = 46177; // Установка номера раздела для запроса
  MB_EXT_ZONE_STATE   = 46192; // Запрос расширенного состояния зоны
  MB_EXT_PART_STATE   = 46200; // Запрос расширенного состояния раздела
  MB_EVENT            = 46264; // Запрос события


  CO_NOLINK = 0;
  CO_NOLINK_FAULT = 2;
  CO_NOLINK_CORESTART = 4;
  CO_NOLINK_STOP = 6;
  CO_NOLINK_UNKNOWN = $FF;

  TYPEDEVICE_ORION = 21;
  TYPEDEVICE_PULT = 22;
  TYPEDEVICE_DEVICE = 23;
  TYPEDEVICE_ZONE = 24;
  TYPEDEVICE_OUTKEY = 25;
  TYPEDEVICE_READER = 26;
  TYPEDEVICE_PART = 27;
  TYPEDEVICE_PARTGROUP = 28;

  BASE_ROSTEK_MSG = 13000;
  ORION_ENABLE_MSG = 13501;
  ORION_DISABLE_MSG = 13502;

  ZONE_DISARM_MSG = 13551;
  ZONE_GRDISARM_MSG = 13552;
  ZONE_ARM_MSG = 13553;
  ZONE_GRARM_MSG = 13554;
  ZONE_RESET_MSG = 13555;
  ZONE_OFFAUTO_MSG = 13556;
  ZONE_ONAUTO_MSG = 13557;
  ZONE_OFFPUSK_MSG = 13558;
  ZONE_ONPUSK_MSG = 13559;

  PULT_RESET_MSG = 13561;
  DEVICE_RESET_MSG = 13562;
  PART_DISARM_MSG = 13563;
  PART_ARM_MSG = 13564;
  PARTGROUP_DISARM_MSG = 13565;
  PARTGROUP_ARM_MSG = 13566;
  RELAY_OFF_MSG = 13567;
  RELAY_ON_MSG = 13568;

  GET_STATES_MSG = 13600;
  STATEORION_MSG = 13601;
  STATEPULT_MSG = 13602;
  STATEDEVICE_MSG = 13603;
  STATEZONE_MSG = 13604;
  STATEOUTKEY_MSG = 13605;
  STATEREADER_MSG = 13606;
  STATEPART_MSG = 13607;
  STATEPARTGROUP_MSG = 13608;

  POLL_TIMER_PERIOD = 200; {50}
  RECV_TIME = 500;
  RECV_WAIT = RECV_TIME div POLL_TIMER_PERIOD;
  PORT_BUF_SIZE = 256;
  BASE_MSG =  13000;

  PP_DISCONNECTED = 20;

type

  DevOp = (
    DOP_NOP,
    DOP_STOP,

    DOP_SET_TIME,
    DOP_MAX_RELAYS,
    DOP_MAX_ZONES,
    DOP_MAX_PARTS,
    DOP_MAX_ZONESTATES,
    DOP_MAX_PARTSTATES,
    DOP_MAX_EVENTS,
    DOP_MAX_EVENTLEN,
    DOP_HW_INFO,

    DOP_STATE,
    DOP_OUTKEYS_STATE,
    DOP_ZONE_ESTATE_NUM,
    DOP_ZONE_ESTATE,
    DOP_PART_ESTATE_NUM,
    DOP_PART_ESTATE,

    DOP_EVENT,
    DOP_EVENT_SET_READED,

    DOP_CMD
    );



  ParamKind = (PARAM_WORD, PARAM_TIME);

  TBuf = array [0..PORT_BUF_SIZE-1] of byte;

  TAct=(ComPortList, DeviceList, ShleifList, RelayList, ReaderList);


  TOption= record
    LogForm,
    LogFile: boolean;
    FileMask: string;
    Debug: string;
  end;

  TObjectType= (UNKNOWN, PORT, DEVPP, ZONE, OUTKEY, PART, USER);

  TOrionObj= class
  public
    Kind: TObjectType;
    Number,
    ZnType,
    Bigdevice,
    Smalldevice,
    Pultid: word;
    ParentObj: pointer;
    ChildsObj: TList;
    constructor Create;
    destructor Destroy; override;
    function FindChild(Kind: TObjectType; Num: word): word;
  end;

  TLine= class(TOrionObj)
  private
    Port: TObject;
    FSended: boolean;
    FrWait: Longword;
    //
    function GetSended: boolean;
    procedure SetSended(Value: boolean);
    procedure Write;
    procedure Read;
    function NextDev: Pointer;
  public
    CurDev: Pointer;
    cs: TCriticalSection;
    constructor Create;
    destructor Destroy; override;
    property Sended: boolean read GetSended write SetSended;
    property rWait: Longword read FrWait write FrWait;
  end;

  TDev= class(TOrionObj)
    FNoAnswer: byte;
    Op: DevOp;
    TempIndex: word;
    NextOp: DevOp;
    //
    wBuf: TBuf;
    wCount: Word;
    rBuf: TBuf;
    rCount: Word;
    //
    z_c,
    r_c,
    p_c,
    u_c: word;
    StateRequest: boolean;
    function GetConnect: boolean;
    procedure SetConnect(Value: boolean);
    property Connected: boolean read GetConnect write SetConnect;
  public
    constructor Create;
    destructor Destroy; override;
    function NextObj(ObjKind: TObjectType): word;
  end;

  TaMain = class(TaMainKsb)
    MainMenu1: TMainMenu;
    N3: TMenuItem;
    N4: TMenuItem;
    StatusBar1: TStatusBar;
    XML: TXMLDocument;
    Memo1: TMemo;
    PoolTimer: TTimer;
    StateTimer: TTimer;
    N1: TMenuItem;
    N2: TMenuItem;
    Indicator: TShape;

    procedure FormCreate(Sender: TObject);
    procedure ReadParam;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure N3Click(Sender: TObject);
    procedure ClearConfig;
    procedure ReadConfiguration;
    procedure ReadConfigNode(Node: IXMLNode; Parent: Pointer);
    procedure Button1Click(Sender: TObject);
    procedure PoolTimerTimer(Sender: TObject);
    procedure LogTelegram(Caption: String; Buf: TBuf; Count: byte);
    procedure StateTimerTimer(Sender: TObject);
    procedure N1Click(Sender: TObject);
    procedure FormCanResize(Sender: TObject; var NewWidth,
      NewHeight: Integer; var Resize: Boolean);
    procedure IndicatorMouseMove(Sender: TObject; Shift: TShiftState; X,
      Y: Integer);
  public
    procedure Consider(mes: KSBMES; str: string); override;
    procedure Send(mes: KSBMES); overload; override;
    procedure Send(mes: KSBMES; str: PChar); overload; override;
    procedure WriteLog(str: string);
    procedure Log(str: string);
    procedure SetIndicator;
  private
    Exp: boolean;
  end;

  function ExistDebugKey(sub: string): boolean;
  function GetFileVersion(FileName: string; var VerInfo : TVSFixedFileInfo): boolean;
  function ShowVersion(FileName:string): string;




var
  aMain: TaMain;
  Option: TOption;
  GraphicScannerHandle: THandle;
  InitGraphicScanner: Procedure (Left, Top, Col, Row: word); stdcall;
  ViewGraphicScanner: Procedure(Value: boolean); stdcall;
  DrawGraphicScanner: Procedure(m: array of byte; Num: word; Color: dword); stdcall;
  Lines: TList;
  Devs: TList;
  Event: array [0..511] of string;
  RelayState: array [0..1] of string;
  OrionState: array [0..1] of string;


implementation

uses
 IniFiles, connection, DateUtils, constants, Math, Comm;

{$R *.dfm}



procedure TaMain.FormCreate(Sender: TObject);
var
  StartError: Byte;
  s: String;
begin
  StartError:= 0;
  TRY
    NumberApplication:= GetKey('NUMBER', APPLICATION_C2000PP);
    inherited;
    //
    try
      GraphicScannerHandle:= LoadLibrary('GraphicScanner.dll');
      InitGraphicScanner:= GetProcAddress(GraphicScannerHandle, 'InitGraphicScanner');
      ViewGraphicScanner:= GetProcAddress(GraphicScannerHandle, 'ViewGraphicScanner');
      DrawGraphicScanner:= GetProcAddress(GraphicScannerHandle, 'DrawGraphicScanner');
      if GraphicScannerHandle>0 then
      begin
        InitGraphicScanner(0, 0, 30, 25);
        ViewGraphicScanner(True);
      end;
    except
      FreeLibrary(GraphicScannerHandle);
      GraphicScannerHandle:= 0;
    end;
    //
    StartError:= 1;
    ReadParam;
    Log('Старт модуля (вер. ' + ShowVersion (Application.ExeName) + ')');
    //
    StartError:= 2;
    {$IFDEF REAL}
    ReadConfiguration;
    {$ENDIF}
    //
    StartError:= 3;
    Exp:= False;
    PoolTimer.Interval:= POLL_TIMER_PERIOD;
    PoolTimer.Enabled:= True;
    StatusBar1.Panels.Items[0].Text:= ' Старт: ' + DateTimeToStr(Now);
    StatusBar1.Panels.Items[2].Text:=
      Format(' Net=%d Big=%d, ', [ ModuleNetDevice, ModuleBigDevice ] ) +
      GetKey('COMMENT','Комментарий...');

  EXCEPT
    On E: Exception do
    begin
      case StartError of
        0: s:= 'Ошибка инициализации драйвера';
        1: s:= 'Ошибка чтения файла Setting.ini';
        2: s:= 'Ошибка чтения файла ' + Option.FileMask + '.xml';
        3: s:= 'Ошибка завершения инициализации драйвера';
        else s:= '';
      end;
      Log( Format( '%s (%s)', [s, E.Message] ) );
      Close;
    end;
  END;

  Indicator.Parent:= StatusBar1;
  Indicator.Left:= StatusBar1.Panels.Items[0].Width + 4;
  Indicator.Top:= 3;
  Indicator.Shape:= stCircle;
  Indicator.Visible:= True;
  Indicator.Width:= 14;
  Indicator.Height:= 16;
  Indicator.Pen.Color:= clGray;
  Indicator.Brush.Color:= clRed;
  Indicator.ShowHint:= True;  
end;


procedure TaMain.FormCloseQuery(Sender: TObject;
  var CanClose: Boolean);
begin
  setkey('POS_LEFT', left);
  setkey('POS_TOP', top);
  setkey('POS_WIDTH', width);
  setkey('POS_HEIGHT', height);
  Log('Останов модуля');
  inherited;
end;


function ExistDebugKey(sub: string): boolean;
var
  p1: word;

begin
  Result:= False;

  with Option do begin
    p1:= pos(sub, Debug);
    if p1=0 then
      exit;
    if p1>1 then
    if not (Debug[p1-1] in [' ', ';', ',', '.']) then
      exit;
    if (p1+Length(sub)-1)<Length(Debug) then
    if not (Debug[p1+Length(sub)] in [' ', ';', ',', '.']) then
      exit;
  end;

  Result:= True;
end;

procedure TaMain.ReadParam;
begin
  with Option do
  begin
//    NetDevice:= getkey('NetDevice', 1);
    FileMask:= GetKey('FileMask', '');
    if FileMask='' then
    begin
      FileMask:= ExtractFileName(ParamStr(0));
      Delete(FileMask, length(FileMask)-3, 4);
    end;
    LogForm:= strtoint(getkey('LogForm', '1')) = 1;
    LogFile:= strtoint(getkey('LogFile', '1')) = 1;
    Debug:= getkey('Debug', '');
  end;
  left:= strtoint (getkey('POS_LEFT','0'));
  top:= strtoint (getkey('POS_TOP','0'));
  width:= strtoint (getkey('POS_WIDTH','400'));
  height:= strtoint (getkey('POS_HEIGHT','450'));
end;


procedure TaMain.WriteLog(str: string);
var
  tf: TextFile;
  SysTime: SYSTEMTIME;
  FileName, OldFileName, CurDir, OldDir, s: string;
  AYear, AMonth, ADay, AHour, AMinute, ASecond, AMilliSecond: word;
  hFile, fileSize: Integer;

begin
  CurDir:= ReadPath();
  with Option do begin
    FileName:= FileMask + '.log';
    hFile:= FileOpen(CurDir + FileName, fmOpenRead);
    fileSize:= GetFileSize(hFile, nil);
    FileClose(hFile);
    if fileSize>MAX_LOG_SIZE then
    begin
      DecodeDateTime (now, AYear, AMonth, ADay, AHour, AMinute, ASecond, AMilliSecond);
      s:= '_' + Format('%u%.2u%.2u_%.2u%.2u_%.2u%.3u',
        [AYear, AMonth, ADay, AHour, AMinute, ASecond, AMilliSecond]);
      OldFileName:= Option.FileMask + s + '.log';
      //
      OldDir:= CurDir + 'DrvC2000ppFiles\';
      if not DirectoryExists(OldDir) then
        CreateDir(OldDir);
      //
      if not RenameFile (CurDir + FileName, OldDir + OldFileName) then
        str:= str + #13#10' Ошибка переименования файла (' + CurDir + FileName + '): '+ IntToStr(GetLastError);
    end;
  end;
  //
  AssignFile(tf, CurDir + FileName);
  TRY
    if FileExists(CurDir + FileName)
      then Append(tf)
      else rewrite(tf);
    GetLocalTime(SysTime);
    Inc(LogCount);
    Writeln
      (tf,
      Format('%u-%.2u/%.2u/%.4u-%.2u:%.2u:%.2u ',
        [LogCount, SysTime.wDay, SysTime.wMonth, SysTime.wYear, SysTime.wHour,
        SysTime.wMinute, SysTime.wSecond] ) + str
      );
    Flush(tf);
  FINALLY
   CloseFile(tf);
  END;
end;


procedure TaMain.Log(str: string);
begin
  if Option.LogFile then
    WriteLog(str);
  if Option.LogForm then
    Memo1.Lines.Add(DateTimeToStr(Now) +' '+ str);
  //
  while memo1.Lines.Count>1000 do begin
    memo1.Lines.BeginUpdate;
    memo1.Lines.Delete(0);
    memo1.Lines.EndUpdate;
  end;
end;



function GetFileVersion(FileName: string; var VerInfo : TVSFixedFileInfo): boolean;
var
  InfoSize, puLen: DWORD;
  Pt, InfoPtr: Pointer;
begin
  InfoSize := GetFileVersionInfoSize( PChar(FileName), puLen );
  FillChar(VerInfo, SizeOf(TVSFixedFileInfo), 0);
  if InfoSize > 0 then
  begin
    GetMem(Pt,InfoSize);
    GetFileVersionInfo( PChar(FileName), 0, InfoSize, Pt);
    VerQueryValue(Pt,'\',InfoPtr,puLen);
    Move(InfoPtr^, VerInfo, sizeof(TVSFixedFileInfo) );
    FreeMem(Pt);
    Result := True;
  end
  else
   Result := False;
end;


function ShowVersion(FileName:string): string;
var
  VerInfo : TVSFixedFileInfo;
begin
  if GetFileVersion(FileName, VerInfo) then
    Result:= Format('%u.%u.%u.%u',
      [HiWord(VerInfo.dwProductVersionMS), LoWord(VerInfo.dwProductVersionMS),
       HiWord(VerInfo.dwProductVersionLS), LoWord(VerInfo.dwProductVersionLS)])
  else
    Result:='UNKNOWN';
end;




(* --------------- *)
(*  Configuration  *)
(* --------------- *)

procedure TaMain.ClearConfig;
{var
  Obj: TOrionObj;
 }
begin
{
  while Objects.Count>0 do
  begin
    Obj:= Objects.Items[0];
    Obj.Free;
    Objects.Remove(Obj);
  end;
 }
end;


procedure TaMain.ReadConfiguration;
begin
  with Xml, Option do
  begin
    Active:= true;
    Log('Чтение файла '+ FileMask + '.xml ...');
    LoadFromFile('.\'+ FileMask + '.xml');
    ClearConfig;
    ReadConfigNode(DocumentElement, nil);
    Log('Файл '+ FileMask + '.xml прочитан');
    Active:= False;
  end;
end;


procedure TaMain.ReadConfigNode(Node: IXMLNode; Parent: pointer);
var
  XmlDocNode: IXMLNode;
  i: word;
  pObj: pointer;
  s: string;

begin
  for i:= 1 to Node.ChildNodes.Count do
  begin
    pObj:= nil;
    XmlDocNode:= Node.ChildNodes.Get(i-1);

    if XmlDocNode.NodeName='Line' then
    begin
      s:= Format('%s Port=%s Parameters: %s',
        [XmlDocNode.NodeName,
        XmlDocNode.Attributes['Port'],
        XmlDocNode.Attributes['Parameters'] ]);
      Log(s);
      //
      pObj:= TLine.Create;
      with TLine(pObj) do begin
        ParentObj:= Parent;
        Port:= TComPort.Create(
            XmlDocNode.Attributes['Port'],
            XmlDocNode.Attributes['Parameters']);
        TComPort(Port).Owner:= pObj;
      end;
    end;


    if XmlDocNode.NodeName='Pp' then
    begin
      s:= Format('%s Number=%s Pultid=%s Id=%s',
        [XmlDocNode.NodeName,
        XmlDocNode.Attributes['Number'],
        XmlDocNode.Attributes['Pultid'],
        XmlDocNode.Attributes['Id'] ]);
      Log(s);
      //
      pObj:= TDev.Create;
      with TDev(pObj) do begin
        Number:= XmlDocNode.Attributes['Number'];
        Pultid:= XmlDocNode.Attributes['Pultid'];
        Bigdevice:= XmlDocNode.Attributes['Id'];
        ParentObj:= Parent;
        TOrionObj(ParentObj).ChildsObj.Add(pObj);
        Devs.Add(pObj);
        //
        TempIndex:= $FFFF;
        Op:= DOP_OUTKEYS_STATE;
        {$IFDEF MASTER}
        Op:= DOP_SET_TIME;
        {$ENDIF}
      end;
    end;

    if XmlDocNode.NodeName='Zone' then
    begin
      s:= Format('%s Number=%s Type=%s Id=%s',
        [XmlDocNode.NodeName,
        XmlDocNode.Attributes['Number'],
        XmlDocNode.Attributes['Type'],
        XmlDocNode.Attributes['Id'] ]);
      Log(s);
      //
      pObj:= TOrionObj.Create;
      with TOrionObj(pObj) do begin
        Kind:= ZONE;
        Number:= XmlDocNode.Attributes['Number'];
        ZnType:= XmlDocNode.Attributes['Type'];
        Bigdevice:= TOrionObj(Parent).Pultid;
        Smalldevice:= XmlDocNode.Attributes['Id'];
        ParentObj:= Parent;
        TOrionObj(ParentObj).ChildsObj.Add(pObj);
        inc(TDev(ParentObj).z_c);
      end;
    end;


    if XmlDocNode.NodeName='Output' then
    begin
      s:= Format('%s Number=%s Id=%s',
        [XmlDocNode.NodeName,
        XmlDocNode.Attributes['Number'],
        XmlDocNode.Attributes['Id'] ]);
      Log(s);
      //
      pObj:= TOrionObj.Create;
      with TOrionObj(pObj) do begin
        Kind:= OUTKEY;
        Number:= XmlDocNode.Attributes['Number'];
        Bigdevice:= TOrionObj(Parent).Pultid;
        Smalldevice:= XmlDocNode.Attributes['Id'];
        ParentObj:= Parent;
        TOrionObj(ParentObj).ChildsObj.Add(pObj);
        inc(TDev(ParentObj).r_c);
      end;
    end;


    if XmlDocNode.NodeName='Part' then
    begin
      s:= Format('%s Number=%s Id=%s',
        [XmlDocNode.NodeName,
        XmlDocNode.Attributes['Number'],
        XmlDocNode.Attributes['Id'] ]);
      Log(s);
      //
      pObj:= TOrionObj.Create;
      with TOrionObj(pObj) do begin
        Kind:= PART;
        Number:= XmlDocNode.Attributes['Number'];
        Bigdevice:= TOrionObj(Parent).Pultid;
        Smalldevice:= XmlDocNode.Attributes['Id'];
        ParentObj:= Parent;
        TOrionObj(ParentObj).ChildsObj.Add(pObj);
        inc(TDev(ParentObj).p_c);
      end;
    end;


    if XmlDocNode.NodeName='User' then
    begin
      s:= Format('%s Number=%s Id=%s',
        [XmlDocNode.NodeName,
        XmlDocNode.Attributes['Number'],
        XmlDocNode.Attributes['Id'] ]);
      Log(s);
      //
      pObj:= TOrionObj.Create;
      with TOrionObj(pObj) do begin
        Kind:= USER;
        Number:= XmlDocNode.Attributes['Number'];
        Bigdevice:= TOrionObj(Parent).Pultid;
        Smalldevice:= XmlDocNode.Attributes['Id'];
        ParentObj:= Parent;
        TOrionObj(ParentObj).ChildsObj.Add(pObj);
        inc(TDev(ParentObj).u_c);
      end;
    end;

    ReadConfigNode(XmlDocNode, pObj);
  end;
end;



(* ------------------------------------- *)
(*   O R I O N O B J,  L I N E,  D E V   *)
(* ------------------------------------- *)

{ TOrionObj }
constructor TOrionObj.Create;
begin
  ChildsObj:= TList.Create;
  kind:= UNKNOWN;
end;

destructor TOrionObj.Destroy;
begin
  while ChildsObj.Count>0 do
  begin
    TOrionObj(ChildsObj.Items[0]).Free;
    ChildsObj.Delete(0);
  end;
  inherited;
end;

function TOrionObj.FindChild(Kind: TObjectType; Num: word): word;
var
  i: word;
  Obj: TOrionObj;
begin
  Result:= $FFFF;
  for i:=1 to ChildsObj.Count do
  begin
    Obj:= ChildsObj.Items[i-1];
    if (Obj.Kind = Kind)and(Obj.Number = Num) then
    begin
      Result:= i-1;
      Break;
    end
    else
      continue;

  end;

end;

{ TLine }
constructor TLine.Create;
begin
  inherited;

  Port:= Nil;
  //
  cs:= TCriticalSection.Create;
  Sended:= FALSE;
  //
  Lines.Add(Self);
end;

destructor TLine.Destroy;
begin
  Lines.Remove(Self);
  cs.Free;
  inherited;
end;

procedure TLine.SetSended(Value: boolean);
var
  CDev: TDev;
begin
  cs.Enter;
  FSended:= Value;
  if FSended then
  with cDev do begin
    cDev:= CurDev;
    rCount:= 0;
    FillChar(rBuf, sizeof(rBuf), 0);
  end;
  cs.Leave;
end;

function TLine.GetSended: boolean;
begin
  cs.Enter;
  Result:= FSended;
  cs.Leave;
end;

procedure TLine.Write;
var
  crc: word;
begin
  if not Assigned (Port) then
    exit;


  with TDev(CurDev) do begin
    crc:= CRC16(wBuf, wCount);
    wBuf[wCount]:= hi(crc);
    wBuf[wCount + 1]:= lo(crc);
    inc(wCount, 2);

    if (Port is TComPort) then
    begin
      Sended:= True;
      rWait:= RECV_WAIT;
      TComPort(Port).pwBuf:= @(wBuf);
      TComPort(Port).pwCount:= @(wCount);
      TComPort(Port).prBuf:= @(rBuf);
      TComPort(Port).prCount:= @(rCount);
      TComPort(Port).Write;
    end;

  end;
end;


function TLine.NextDev: Pointer;
var
  Index: word;

begin

  case ChildsObj.Count of

    0:; // Ситуация: Нет

    1: // Ситуация: Один
      CurDev:= ChildsObj.Items[0];

    else
      if CurDev = Nil then // Ситуация: Не было
        CurDev:= ChildsObj.First
      else if CurDev = ChildsObj.Last then // Ситуация: Последний
        CurDev:= ChildsObj.First
      else begin
        Index:= ChildsObj.IndexOf(CurDev);
        CurDev:= ChildsObj.Items[Index + 1];
      end;

  end;// case

  Result:= CurDev;

end;



{ TDev }
constructor TDev.Create;
begin
  inherited;
  FNoAnswer:= PP_DISCONNECTED;
  rCount:= 0;
  NextOp:= DOP_NOP;
  FillChar(rBuf, PORT_BUF_SIZE, 0);
  z_c:= 0;
  r_c:= 0;
  p_c:= 0;
  StateRequest:= False;
end;

destructor TDev.Destroy;
begin
  inherited;
end;

function TDev.GetConnect: boolean;
begin
  Result:= False;
  if FNoAnswer < PP_DISCONNECTED then
    Result:= True;
end;

procedure TDev.SetConnect(Value: boolean);
var
  mes: KSBMES;
  s: string;

begin
  with aMain do begin

    if (Value = TRUE) then
    begin
      if (FNoAnswer >= PP_DISCONNECTED) then
      begin
        Init(mes);
        mes.SysDevice:= SYSTEM_OPS;
        mes.TypeDevice:= TYPEDEVICE_ORION;
        mes.NetDevice:= ModuleNetDevice;
        mes.BigDevice:= Bigdevice;
        mes.Code:= ORION_ENABLE_MSG;
        Send(mes);
        s:= Format('PP #%d [%d] СОБЫТИЕ >> %s',
          [ Bigdevice,
          Number,
          OrionState[1] ] );
        Log(s);
      end;
      //
      FNoAnswer:= 0;
    end

    else if (Value = FALSE) and (FNoAnswer < PP_DISCONNECTED) then
    begin
      inc(FNoAnswer);
      //
      if (FNoAnswer = PP_DISCONNECTED)  then
      begin
        Init(mes);
        mes.SysDevice:= SYSTEM_OPS;
        mes.TypeDevice:= TYPEDEVICE_ORION;
        mes.NetDevice:= ModuleNetDevice;
        mes.BigDevice:= Bigdevice;
        mes.Code:= ORION_DISABLE_MSG;
        Send(mes);
        s:= Format('PP #%d [%d] СОБЫТИЕ >> %s',
          [ Bigdevice,
          Number,
          OrionState[0] ] );
        Log(s);
      end;

    end

  end;//with
end;


function TDev.NextObj(ObjKind: TObjectType): word;
var
  i: word;
begin
  Result:= $FFFF;

  if ObjKind = ZONE then
  if z_c = 0 then
    exit;
  if ObjKind = PART then
  if p_c = 0 then
    exit;
  if ObjKind = OUTKEY then
  if r_c = 0 then
    exit;

  for i:= TempIndex + 1 to ChildsObj.Count-1 do
  if (TOrionObj(ChildsObj.Items[i]).Kind = ObjKind) then
  begin
    Result:= i;
    break;
  end;
end;                 

(* ------------- *)
(*   T I M E R   *)
(* ------------- *)

procedure TaMain.PoolTimerTimer(Sender: TObject);
var
  i: word;
  cLine: TLine;
  cDev: TDev;
  cObj: TOrionObj;
  s: string;
  Address: word;


begin

  for i:= 1 to Lines.Count do
  begin
    cLine:= Lines.Items[i-1];
    if not Assigned (cLine.Port) then
      continue;

    // НЕТ проверки открытости линии


    with cLine, cDev do
    begin
    TRY

      cDev:= CurDev;
      //

      if ExistDebugKey('TIC') then
      if cDev<>Nil then
      begin
        log('');
        s:= Format('tic >> (op=%d, s=%d, w=%d)', [ord(cDev.Op), ord(Sended), rWait]);
        log(s);
      end;

      { ожидание приема... }
      if (Sended) and (rWait>0) then
      begin
        rWait:= rWait - 1;
        continue;
      end;

      { конец приема }
      // при старте CurDev=Nil
      if cDev<>Nil then
      if not Sended then
      begin {обработка приема}
        Connected:= True;

        if ExistDebugKey('COM') then
          LogTelegram('R> ', rBuf, rCount);

        if (cDev.Number<>rBuf[0]) then
          Log( Format('ОШИБКА ПРИЕМА. PP #%d в запросе, PP #%d в ответе',
              [ cDev.Number, rBuf[0] ] ));

        if (rBuf[1] = (wBuf[1] + $80)) then
        begin
          case rBuf[2] of
            1: s:= 'Принятый код функции не может быть обработан на ведомом';
            2: s:= 'Адрес данных в запросе не доступен данному ведомому';
            3: s:= 'Величина в поле данных запроса является недопустимой для ведомого';
            6: s:= 'Ведомый занят обработкой команды. Повторите запрос позже';
            15: s:= 'Запрошенные данные пока не получены. Повторите запрос позже';
            else s:= 'Причина неизвестна';
          end;
          Log( Format('Ошибка приема #%d. %s ', [rBuf[2], s]) );

          case rBuf[2] of
            1:
            begin
              Log( Format('Ошибка настройки С2000-ПП #%d [%d]',
                [Bigdevice,
                Number]) );
                PoolTimer.Enabled:= False;
              Close;
            end;
            2, 3:
            begin
              Log( Format('Ошибка в файле %s.xml для С2000-ПП #%d [%d]',
                [Option.FileMask,
                Bigdevice,
                Number]) );
              PoolTimer.Enabled:= False;
              Close;
            end;
          end;
        end

        else case Op of

          DOP_SET_TIME:
          begin
            TempIndex:= $FFFF;
            Op:= DOP_ZONE_ESTATE_NUM;
            Log( Format ('Установлено время: %.2d:%.2d:%.2d %.2d.%.2d.20%d',
              [ wBuf[7], wBuf[8], wBuf[9], wBuf[10], wBuf[11], wBuf[12] ] ) );
          end;

          DOP_MAX_RELAYS:
          begin
            Op:= DOP_MAX_ZONES;
            Log( Format ('Максимальное количество реле: %d', [ 256*rBuf[3] + rBuf[4]] ) );
          end;

          DOP_MAX_ZONES:
          begin
            Op:= DOP_MAX_PARTS;
            Log( Format ('Максимальное количество зон: %d', [ 256*rBuf[3] + rBuf[4]] ) );
          end;

          DOP_MAX_PARTS:
          begin
            Op:= DOP_MAX_ZONESTATES;
            Log( Format ('Максимальное количество разделов: %d', [ 256*rBuf[3] + rBuf[4]] ) );
          end;

          DOP_MAX_ZONESTATES:
          begin
            Op:= DOP_MAX_PARTSTATES;
            Log( Format ('Максимальное количество состояний зоны: %d', [ 256*rBuf[3] + rBuf[4]] ) );
          end;

          DOP_MAX_PARTSTATES:
          begin
            Op:= DOP_MAX_EVENTS;
            Log( Format ('Максимальное количество состояний раздела: %d', [ 256*rBuf[3] + rBuf[4]] ) );
          end;

          DOP_MAX_EVENTS:
          begin
            Op:= DOP_MAX_EVENTLEN;
            Log( Format ('Максимальное количество событий: %d', [ 256*rBuf[3] + rBuf[4]] ) );
          end;

          DOP_MAX_EVENTLEN:
          begin
            Op:= DOP_HW_INFO;
            Log( Format ('Максимальная длина события: %d', [ 256*rBuf[3] + rBuf[4]] ) );
          end;

          DOP_HW_INFO:
          begin
            Op:= DOP_ZONE_ESTATE_NUM;
            Log( Format ('HW инфо: (%d, %d)', [ 256*rBuf[3] + rBuf[4], 256*rBuf[5] + rBuf[6] ] ) );
          end;

          DOP_STATE:
          begin
            Read;
            inc(TempIndex);
            if TempIndex >= cDev.ChildsObj.Count then
              Op:= DOP_EVENT;
          end;

          DOP_OUTKEYS_STATE:
          begin
            Read;
            TempIndex:= NextObj(OUTKEY);
            if TempIndex = $FFFF then
              Op:= DOP_ZONE_ESTATE_NUM;
          end;

          DOP_ZONE_ESTATE_NUM:
          begin
            Op:= DOP_ZONE_ESTATE;
          end;

          DOP_ZONE_ESTATE:
          begin
            Read;
            TempIndex:= NextObj(ZONE);
            if TempIndex <> $FFFF
              then Op:= DOP_ZONE_ESTATE_NUM
              else Op:= DOP_PART_ESTATE_NUM;
          end;

          DOP_PART_ESTATE_NUM:
          begin
            Op:= DOP_PART_ESTATE;
          end;

          DOP_PART_ESTATE:
          begin
            Read;
            TempIndex:= NextObj(PART);
            if TempIndex <> $FFFF
              then Op:= DOP_PART_ESTATE_NUM
              else Op:= DOP_EVENT;
          end;

          DOP_EVENT: {r}
          begin
            Read;
            if (rBuf[3]<>0) or (rBuf[4]<>0) or (rBuf[5]<>0) then
              Op:= DOP_EVENT_SET_READED
            else if StateRequest and (Not StateTimer.Enabled) then
            begin
              StateRequest:= False;
              TempIndex:= $FFFF;
              Op:= DOP_OUTKEYS_STATE;
            end
            else if (NextOp = DOP_OUTKEYS_STATE) then
            begin
              TempIndex:= $FFFF;
              Op:= DOP_OUTKEYS_STATE;
              NextOp:= DOP_NOP;
            end;

          end;

          DOP_EVENT_SET_READED: {r}
          begin
            {
            if (wBuf[4] = rBuf[4]) and (wBuf[5] = rBuf[5]) then
              Log( 'Подтверждение. Прочитано >> #' + IntToStr(256 * rBuf[4] + rBuf[5]) );
            }
            Op:= DOP_EVENT;
          end;

          DOP_CMD:
          begin
            //
          end;
        end; //case Op

        {  R  ^^^  }
      end {обработка приема}

      else
      begin
        Connected:= False;
        //нет ответа
        //.....
      end;







      {  W  }
      { переход к сл. устройству }
      { формирование посылки устр-ву }
      cDev:= NextDev;
      if cDev = Nil then
        continue;

      if Op = DOP_OUTKEYS_STATE then
      if TempIndex = $FFFF then
      begin
        TempIndex:= NextObj(OUTKEY);
        if TempIndex = $FFFF then
          Op:= DOP_ZONE_ESTATE_NUM;
      end;

      if Op = DOP_ZONE_ESTATE_NUM then
      if TempIndex = $FFFF then
      begin
        TempIndex:= NextObj(ZONE);
        if TempIndex = $FFFF then
          Op:= DOP_PART_ESTATE_NUM;
      end;

      if Op = DOP_PART_ESTATE_NUM then
      if TempIndex = $FFFF then
      begin
        TempIndex:= NextObj(PART);
        if TempIndex = $FFFF then
          Op:= DOP_EVENT;
      end;


      case Op of

        DOP_SET_TIME:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $10;
          wBuf[2]:= hi(MB_DATATIME);
          wBuf[3]:= lo(MB_DATATIME);
          wBuf[4]:= hi(3);
          wBuf[5]:= lo(3);
          wBuf[6]:= 6;
          wBuf[7]:= HourOf(now);
          wBuf[8]:= MinuteOf(now);
          wBuf[9]:= SecondOf(now);
          wBuf[10]:= DayOf(now);
          wBuf[11]:= MonthOf(now);
          wBuf[12]:= YearOf(now) mod 100;
          wCount:= 13;
          Write;
        end;

        DOP_MAX_RELAYS:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_MAX_RELAYS);
          wBuf[3]:= lo(MB_MAX_RELAYS);
          wBuf[4]:= hi(1);
          wBuf[5]:= lo(1);
          wCount:= 6;
          Write;
        end;

        DOP_MAX_ZONES:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_MAX_ZONES);
          wBuf[3]:= lo(MB_MAX_ZONES);
          wBuf[4]:= hi(1);
          wBuf[5]:= lo(1);
          wCount:= 6;
          Write;
        end;

        DOP_MAX_PARTS:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_MAX_PARTS);
          wBuf[3]:= lo(MB_MAX_PARTS);
          wBuf[4]:= hi(1);
          wBuf[5]:= lo(1);
          wCount:= 6;
          Write;
        end;

        DOP_MAX_ZONESTATES:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_MAX_ZONESTATES);
          wBuf[3]:= lo(MB_MAX_ZONESTATES);
          wBuf[4]:= hi(1);
          wBuf[5]:= lo(1);
          wCount:= 6;
          Write;
        end;

        DOP_MAX_PARTSTATES:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_MAX_PARTSTATES);
          wBuf[3]:= lo(MB_MAX_PARTSTATES);
          wBuf[4]:= hi(1);
          wBuf[5]:= lo(1);
          wCount:= 6;
          Write;
        end;

        DOP_MAX_EVENTS:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_MAX_EVENTS);
          wBuf[3]:= lo(MB_MAX_EVENTS);
          wBuf[4]:= hi(1);
          wBuf[5]:= lo(1);
          wCount:= 6;
          Write;
        end;

        DOP_MAX_EVENTLEN:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_MAX_EVENTLEN);
          wBuf[3]:= lo(MB_MAX_EVENTLEN);
          wBuf[4]:= hi(1);
          wBuf[5]:= lo(1);
          wCount:= 6;
          Write;
        end;

        DOP_HW_INFO:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_HW_INFO);
          wBuf[3]:= lo(MB_HW_INFO);
          wBuf[4]:= hi(2);
          wBuf[5]:= lo(2);
          wCount:= 6;
          Write;
        end;

        DOP_STATE:
        begin                          
          cObj:= ChildsObj.Items[TempIndex];
          if cObj.Kind = ZONE then
            Address:= MB_BASE_ADR_ZONE + cObj.Number
          else if cObj.Kind = OUTKEY then
            Address:= MB_BASE_ADR_OUTKEY + cObj.Number
          else if cObj.Kind = PART then
            Address:= MB_BASE_ADR_PART + cObj.Number;
          //
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(Address);
          wBuf[3]:= lo(Address);
          wBuf[4]:= hi(1);
          wBuf[5]:= lo(1);
          wCount:= 6;
          Write;
        end;

        DOP_OUTKEYS_STATE:
        begin
          cObj:= ChildsObj.Items[TempIndex];
          if cObj.Kind = OUTKEY then
            Address:= MB_BASE_ADR_OUTKEY + cObj.Number - 1;
          //
          wBuf[0]:= Number;
          wBuf[1]:= $01;
          wBuf[2]:= hi(Address);
          wBuf[3]:= lo(Address);
          wBuf[4]:= hi(1);
          wBuf[5]:= lo(1);
          wCount:= 6;
          Write;
        end;

        DOP_ZONE_ESTATE_NUM:
        begin
          cObj:= ChildsObj.Items[TempIndex];
          wBuf[0]:= Number;
          wBuf[1]:= $06;
          wBuf[2]:= hi(MB_SET_ZONE_NUM);
          wBuf[3]:= lo(MB_SET_ZONE_NUM);
          wBuf[4]:= hi(cObj.Number);
          wBuf[5]:= lo(cObj.Number);
          wCount:= 6;
          Write;
        end;

        DOP_ZONE_ESTATE:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_EXT_ZONE_STATE);
          wBuf[3]:= lo(MB_EXT_ZONE_STATE);
          wBuf[4]:= hi(5);
          wBuf[5]:= lo(5);
          wCount:= 6;
          Write;
        end;

        DOP_PART_ESTATE_NUM:
        begin
          cObj:= ChildsObj.Items[TempIndex];
          wBuf[0]:= Number;
          wBuf[1]:= $06;
          wBuf[2]:= hi(MB_SET_PART_NUM);
          wBuf[3]:= lo(MB_SET_PART_NUM);
          wBuf[4]:= hi(cObj.Number);
          wBuf[5]:= lo(cObj.Number);
          wCount:= 6;
          Write;
        end;

        DOP_PART_ESTATE:
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_EXT_PART_STATE);
          wBuf[3]:= lo(MB_EXT_PART_STATE);
          wBuf[4]:= hi(8);
          wBuf[5]:= lo(8);
          wCount:= 6;
          Write;
        end;

        DOP_EVENT: {w}
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $03;
          wBuf[2]:= hi(MB_EVENT);
          wBuf[3]:= lo(MB_EVENT);
          wBuf[4]:= hi(14);
          wBuf[5]:= lo(14);
          wCount:= 6;
          Write;
        end;

        DOP_EVENT_SET_READED: {w}
        begin
          wBuf[0]:= Number;
          wBuf[1]:= $06;
          wBuf[2]:= hi(MB_EVENT_IS_READED);
          wBuf[3]:= lo(MB_EVENT_IS_READED);
          wBuf[4]:= rBuf[3];
          wBuf[5]:= rBuf[4];
          wCount:= 6;
          Write;
        end;

        DOP_CMD:
        begin
          //
        end;

      end; //case Op

      //
      if ExistDebugKey('COM') then
        LogTelegram('W> ', wBuf, wCount);

      Exp:= False;

    EXCEPT
      if not Exp then
      begin
        Exp:= True;
        if ExistDebugKey('EXP') then
          Log( Format ('Порт %s - ошибка приема...', [TComPort(cLine.Port).FName]) );
      end;

    END;
    end; //with

  end; //for

  SetIndicator;
end;




procedure TLine.READ;
var
  s: String;
  mes: KSBMES;
  i: word;
  cDev: TDev;
  Childindex: word;
  Child: TOrionObj;
  SyntNorma: boolean;

begin
  cDev:= CurDev;
  with cDev, aMain do begin
    case Op of

      DOP_OUTKEYS_STATE:
      begin
        Child:= ChildsObj.Items[TempIndex];
        s:= Format('PP #%d [%d] Реле #%d [%d] Состояние >> %s (%d)',
          [ cDev.Bigdevice,
          cDev.Number,
          Child.Smalldevice,
          Child.Number,
          RelayState[rBuf[3]],
          rBuf[3] ] );

        Init(mes);
        mes.NetDevice:= ModuleNetDevice;
        mes.BigDevice:= Child.Bigdevice;
        mes.SmallDevice:= Child.Smalldevice;
        if rBuf[3]=0
          then mes.Level:= 402
          else mes.Level:= 401;
        mes.TypeDevice:= TYPEDEVICE_OUTKEY;
        mes.Code:= STATEOUTKEY_MSG;
        Send(mes);
        Log(s);
      end;

      DOP_ZONE_ESTATE:
      begin
        Childindex:= cDev.FindChild( ZONE, 256*rBuf[3] + rBuf[4] );
        if Childindex<>$FFFF
          then Child:= cDev.ChildsObj.Items[Childindex]
          else begin
            Log( Format('PP #%d [%d] Зона [%d] не найдена в файле %s.xml !!!',
              [ cDev.Bigdevice,
              cDev.Number,
              256*rBuf[3] + rBuf[4],
              Option.FileMask ] ));
            exit;
          end;

        s:= Format('PP #%d [%d] Зона #%d [%d] Состояние >>',
          [ cDev.Bigdevice,
          cDev.Number,
          Child.Smalldevice,
          256*rBuf[3] + rBuf[4] ] );



        SyntNorma:= True; // new 1.1
        for i:= 1 to rBuf[5] do
        begin
          s:= s + Format(' %s (%d)', [ Event[ rBuf[5 + i] ], rBuf[5 + i] ] );
          if Child<>Nil then
          begin
            Init(mes);
            mes.NetDevice:= ModuleNetDevice;
            mes.BigDevice:= Child.Bigdevice;
            mes.SmallDevice:= Child.Smalldevice;
            mes.Level:= rBuf[5 + i];
            mes.TypeDevice:= TYPEDEVICE_ZONE;
            mes.Code:= STATEZONE_MSG;
            //
            if (Child.ZnType = 3) then
            if (Child.Smalldevice = 0) then
            begin
              mes.TypeDevice:= TYPEDEVICE_PULT;
              mes.Code:= STATEPULT_MSG;
            end
            else
            begin
              mes.TypeDevice:= TYPEDEVICE_DEVICE;
              mes.Code:= STATEDEVICE_MSG;
            end;
            //
            Send(mes);
            //
            case mes.Code of
              STATEZONE_MSG:
                case mes.Level of
                  2, 41, 45, 82, 165, 189,
                  190, 192, 194, 196, 198,
                  202, 205, 211, 212, 214,
                  215, 222, 224, 225:
                    SyntNorma:= False;
                end;
              STATEDEVICE_MSG, STATEPULT_MSG:
                case mes.Level of
                  2, 189, 190, 198,
                  202, 215, 222:
                    SyntNorma:= False;
                end;
              {
              STATEOUTKEY_MSG:
                case mes.Level of
                  121, 122, 126, 189,
                  190, 215, 222:
                    SyntNorma:= False;
                end;
              STATEPARTGROUP_MSG:;
              }
            end; //case
          end;
        end;
        Log(s);
        //
        if SyntNorma then
        begin
          mes.Level:= $FFFF;
          send(mes);
        end;
      end;


      DOP_PART_ESTATE:
      begin

        Childindex:= cDev.FindChild( PART, 256*rBuf[3] + rBuf[4] );
        if Childindex<>$FFFF
          then Child:= cDev.ChildsObj.Items[Childindex]
          else begin
            Log( Format('PP #%d. Раздел #%d не найден в файле %s.xml !!!',
              [ cDev.Bigdevice,
              cDev.Number,
              256*rBuf[3] + rBuf[4],
              Option.FileMask ] ));
            exit;
          end;

        s:= Format('PP #%d [%d] Раздел #%d [%d] Состояние >>',
          [ cDev.Bigdevice,
          cDev.Number,
          Child.Smalldevice,
          256*rBuf[3] + rBuf[4] ] );

        for i:= 1 to rBuf[5] do
        begin
          if rBuf[5 + i] = 0 then
            continue;
          s:= s + Format(' %s (%d)', [ Event[ rBuf[5 + i] ], rBuf[5 + i] ] );
          if Child<>Nil then
          begin
            Init(mes);
            mes.NetDevice:= ModuleNetDevice;
            mes.BigDevice:= Child.Bigdevice;
            mes.SmallDevice:= Child.Smalldevice;
            mes.Level:= rBuf[5 + i];
            mes.TypeDevice:= TYPEDEVICE_PART;
            mes.Code:= STATEPART_MSG;
            Send(mes);
          end;
        end;
        Log(s);
      end;


      DOP_EVENT:
      begin
        if (rBuf[3]=0) and
           (rBuf[4]=0) and
           (rBuf[5]=0) and
           (rBuf[6]=0) then
          exit;

        s:= Format('PP #%d [%d] СОБЫТИЕ #%d >> %s (%d)',
          [ cDev.Bigdevice,
          cDev.Number,
          256*rBuf[3] + rBuf[4],
          Event[rBuf[6]],
          rBuf[6] ] );

        Init(mes);
        mes.SysDevice:= 0;
        mes.NetDevice:= ModuleNetDevice;
        mes.Code:= BASE_ROSTEK_MSG + rBuf[6];

        i:= 7;
        while i <= (7 + rBuf[5] - 1) do
        begin
          case rBuf[i] of

            1:
            begin
              Childindex:= cDev.FindChild( USER, 256 * rBuf[i+2] + rBuf[i+3] );
              if Childindex<>$FFFF then
              begin
                Child:= cDev.ChildsObj.Items[Childindex];
                mes.User:= Child.Smalldevice;
                s:= s + Format(' Пользователь #%d [%d]',
                  [ mes.User,
                  256 * rBuf[i+2] + rBuf[i+3] ]);
              end
              else
              begin
                Log( Format('PP #%d [%d] Пользователь [%d] не найден в файле %s.xml !!!',
                  [ cDev.Bigdevice,
                  cDev.Number,
                  256 * rBuf[i+2] + rBuf[i+3],
                  Option.FileMask ] ));
              end;
              inc(i, 4);
            end;

            2:
            begin
              Childindex:= cDev.FindChild( PART, 256 * rBuf[i+2] + rBuf[i+3] );
              if Childindex<>$FFFF then
              begin
                Child:= cDev.ChildsObj.Items[Childindex];
                if (mes.TypeDevice = $FFFF) then
                begin
                  mes.TypeDevice:= TYPEDEVICE_PART;
                  mes.BigDevice:= Child.Bigdevice;                  
                  mes.SmallDevice:= Child.Smalldevice;
                end
                else
                  mes.Partion:= Child.Smalldevice;
                s:= s + Format(' Раздел #%d [%d]',
                  [ Child.Smalldevice,
                  256 * rBuf[i+2] + rBuf[i+3] ]);
              end
              else
              begin
                Log( Format('PP #%d [%d] Раздел [%d] не найден в файле %s.xml !!!',
                  [ cDev.Bigdevice,
                  cDev.Number,
                  256 * rBuf[i+2] + rBuf[i+3],
                  Option.FileMask ] ));
              end;

              {
              if mes.TypeDevice = TYPEDEVICE_PULT then
              begin
                mes.TypeDevice:= TYPEDEVICE_PART;
                mes.SmallDevice:= 256 * rBuf[i+2] + rBuf[i+3];
              end
              else
                mes.Partion:= 256 * rBuf[i+2] + rBuf[i+3];
              }
              
              inc(i, 4);
            end;

            3:
            begin
              Childindex:= cDev.FindChild( ZONE, 256 * rBuf[i+2] + rBuf[i+3] );
              if Childindex<>$FFFF then
              begin
                Child:= cDev.ChildsObj.Items[Childindex];
                mes.BigDevice:= Child.Bigdevice;
                mes.SmallDevice:= Child.Smalldevice;
                s:= s + Format(' Зона #%d [%d]',
                  [ mes.SmallDevice,
                  256 * rBuf[i+2] + rBuf[i+3] ]);
                if (mes.SmallDevice = 0) and (Child.ZnType in [3..5, 8]) then
                  mes.TypeDevice:= TYPEDEVICE_PULT
                else if (mes.SmallDevice <> 0) and (Child.ZnType in [3..5, 8]) then
                  mes.TypeDevice:= TYPEDEVICE_DEVICE
                else mes.TypeDevice:= TYPEDEVICE_ZONE;
              end
              else
              begin
                Log( Format('PP #%d [%d] Зона [%d] не найдена в файле %s.xml !!!',
                  [ cDev.Bigdevice,
                  cDev.Number,
                  256 * rBuf[i+2] + rBuf[i+3],
                  Option.FileMask ] ));
              end;
              inc(i, 4);
            end;

            5:
            begin
              Childindex:= cDev.FindChild( OUTKEY, 256 * rBuf[i+2] + rBuf[i+3] );
              if Childindex<>$FFFF then
              begin
                Child:= cDev.ChildsObj.Items[Childindex];
                mes.BigDevice:= Child.Bigdevice;
                mes.SmallDevice:= Child.Smalldevice;
                s:= s + Format(' Реле #%d [%d]',
                  [ mes.SmallDevice,
                  256 * rBuf[i+2] + rBuf[i+3] ]);
                mes.TypeDevice:= TYPEDEVICE_OUTKEY;
              end
              else
              begin
                Log( Format('PP #%d [%d] Реле [%d] не найдено в файле %s.xml !!!',
                  [ cDev.Bigdevice,
                  cDev.Number,
                  256 * rBuf[i+2] + rBuf[i+3],
                  Option.FileMask ] ));
              end;
              inc(i, 4);
            end;

            7:
            begin

              Childindex:= cDev.FindChild( OUTKEY, 256 * rBuf[i+2] + rBuf[i+3] );
              if Childindex<>$FFFF then
              begin
                Child:= cDev.ChildsObj.Items[Childindex];
                mes.BigDevice:= Child.Bigdevice;
                mes.SmallDevice:= Child.Smalldevice;
                s:= s + Format(' Реле состояние #%d [%d]',
                  [ mes.SmallDevice,
                  256 * rBuf[i+2] + rBuf[i+3] ]);
                mes.TypeDevice:= TYPEDEVICE_OUTKEY;
              end
              else
              begin
                Log( Format('PP #%d [%d] Реле [%d] не найдено в файле %s.xml !!!',
                  [ cDev.Bigdevice,
                  cDev.Number,
                  256 * rBuf[i+2] + rBuf[i+3],
                  Option.FileMask ] ));
              end;
              inc(i, 4);
            end;

            11:
            begin

              try
                if (rBuf[i+5] = 0) or (rBuf[i+6] = 0)
                  then mes.SendTime:= 0
                  else mes.SendTime:= EncodeDateTime(
                    2000 + (rBuf[i+7] mod 100),
                    rBuf[i+6] mod 13,
                    rBuf[i+5] mod 31,
                    rBuf[i+2] mod 24,
                    rBuf[i+3] mod 60,
                    rBuf[i+4] mod 60,
                    0);
                s:= s + Format(', Время: %s', [ DateTimeToStr(mes.SendTime) ]);
              except
              end;

              inc(i, 8);
            end;
            
            24:
            begin
              mes.Num:= 256 * rBuf[i+2] + rBuf[i+3];
              s:= s + Format(' ID раздела: %d', [ mes.Num ]);
              inc(i, 4);
            end;

            else
              inc(i, 4);

          end;//case
        end;//while

        
        if mes.TypeDevice<>$FFFF then
        begin
          aMain.Send(mes);
          aMain.Log(s);          
        end
        else
          aMain.Log(s + '. Не определен объект в ответе от С2000-ПП !!!');

        if rBuf[6] in [250, 251] then
        begin
          StateRequest:= True;
          StateTimer.Enabled:= True;
        end;




      end; // DOP_EVENT:


    end;// Op

  end;// with



end;



procedure TaMain.StateTimerTimer(Sender: TObject);
begin
  inherited;
  StateTimer.Enabled:= False;
end;


(* --------------- *)
(*      KSBMES     *)
(* --------------- *)

procedure TaMain.Send(mes: KSBMES; str: PChar);
var
  s: string;

begin
  inherited;

  mes.Proga:= NumberApplication;
  mes.NumDevice:= mes.SmallDevice;
  s:= Format('SEND: %s Code=%d Sys=%d Type=%d Net=%d Big=%d Small=%d '+
    'Mode=%d Part=%d Lev=%d Us=%d Num=%d Card=%d Mon=%d Cam=%d Prog=%d NumDev=%d' ,
    [
    DateTimeToStr(mes.SendTime),
    mes.Code,
    mes.SysDevice,
    mes.TypeDevice,
    mes.NetDevice,
    mes.BigDevice,
    mes.SmallDevice,
    mes.Mode,
    mes.Partion,
    mes.Level,
    mes.User,
    mes.Num,
    mes.NumCard,
    mes.Monitor,
    mes.Camera,
    mes.Proga,
    mes.NumDevice
    ]);
  if mes.Size > 0 then
    s:= s + Format(' str(%d)=%s', [ mes.Size, Bin2Simbol(str, mes.Size) ]);
  Log(s);
end;


procedure TaMain.Send(mes: KSBMES);
begin
  Send(mes, '');
end;


procedure TaMain.Consider(mes: KSBMES; str: string);
var
  s, s1: String;
  i: word;
  Dev: TDev;
  Use: Boolean;
    
begin

  if (mes.Proga = NumberApplication) and
     (mes.NetDevice = ModuleNetDevice) then
    exit;

  Use:= False;
  
  case mes.Code of
    CHECK_LIVE_PROGRAM,
    KILL_PROGRAM,
    EXIT_PROGRAM,
    GET_STATES_MSG:
      Use:= True;
  end;

  if ((mes.SysDevice = 0) and
     (mes.NetDevice = ModuleNetDevice) and
     (mes.TypeDevice in [21..28]) and
     (mes.Code>=13000) and
     (mes.Code<=13999)) then
    Use:= True;

  if not Use then
    exit;

  
  inherited Consider(mes, str);

  s:= '';
  case mes.Code of

    GET_STATES_MSG:
    begin
      Log( 'Запрос состояний' );
      //
      for i:= 1 to Devs.Count do
      begin
        Dev:= Devs.Items[i-1];
        Init(mes);
        mes.SysDevice:= SYSTEM_OPS;
        mes.TypeDevice:= TYPEDEVICE_ORION;
        mes.NetDevice:= ModuleNetDevice;
        mes.BigDevice:= Dev.Bigdevice;
        if Dev.Connected
          then mes.Level:= ORION_ENABLE_MSG
          else mes.Level:= ORION_DISABLE_MSG;
        mes.Code:= STATEORION_MSG;
        Send(mes);
        //
        Log(
          Format('PP #%d [%d] Состояние >> %s',
          [ Dev.Bigdevice,
          Dev.Number,
          OrionState[ Ord(Dev.Connected) ]  ] )
           );
        //
        Dev.NextOp:= DOP_OUTKEYS_STATE;
      end;
    end;

    ZONE_DISARM_MSG:
    begin
      s:= 'Снять шлейф';
    end;

    ZONE_ARM_MSG:
    begin
      s:= 'Взять шлейф';
    end;

    ZONE_RESET_MSG:
    begin
      s:= 'Сбросить тревоги шлейфа';
    end;

    ZONE_OFFAUTO_MSG:
    begin
      s:= 'Отключить автоматику';
    end;

    ZONE_ONAUTO_MSG:
    begin
      s:= 'Включить автоматику';
    end;

    ZONE_OFFPUSK_MSG:
    begin
      s:= 'Сбросить пуск АСПТ';
    end;

    ZONE_ONPUSK_MSG:
    begin
      s:= 'Дистанционный пуск';
    end;

    PART_DISARM_MSG:
    begin
      s:= 'Снять раздел';
    end;

    PART_ARM_MSG:
    begin
      s:= 'Взять раздел';
    end;

    RELAY_OFF_MSG:
    begin
      s:= 'Выключить реле';
    end;

    RELAY_ON_MSG:
    begin
      s:= 'Включить реле';
    end;
  end;


  if s<>'' then
  begin
    s1:= Format('READ: Code=%d Sys=%d Type=%d Net=%d Big=%d Small=%d '+
      'Mode=%d Part=%d Lev=%d Us=%d Card=%d Mon=%d Cam=%d Prog=%d NumDev=%d' ,
      [
      mes.Code,
      mes.SysDevice,
      mes.TypeDevice,
      mes.NetDevice,
      mes.BigDevice,
      mes.SmallDevice,
      mes.Mode,
      mes.Partion,
      mes.Level,
      mes.User,
      mes.NumCard,
      mes.Monitor,
      mes.Camera,
      mes.Proga,
      mes.NumDevice
      ]);

    if mes.Size > 0 then
      s1:= s1 + Format(' str(%d)=%s', [ mes.Size, str ]);

    Log('READ: ' + s1);
    Log('READ: Получена команда: ' + s);
  end;

end;





//==========================================================================

procedure TaMain.N1Click(Sender: TObject);
begin
  Memo1.Clear;
end;

procedure TaMain.N3Click(Sender: TObject);
begin
  Application.Terminate;
end;












procedure TaMain.Button1Click(Sender: TObject);

var P: Pointer;

begin
  P := nil;
  if Assigned (P) then
    Writeln ('You won''t see this');
  GetMem(P, 1024);	{P valid}
  FreeMem(P, 1024);	{P no longer valid and still not nil}
  if Assigned (P) then
    Writeln ('You''ll see this');
end;





procedure TaMain.LogTelegram(Caption: String; Buf: TBuf; Count: byte);
var
  s: string;
  i: byte;

begin
  //EXIT;
  s:= Caption;
  for i:=1 to Count do
  begin
    s:= s + IntToHex(Buf[i-1], 2);
    if (i<Count) then
      s:= s + '-';
  end;
  Log(s);
end;



procedure TaMain.FormCanResize(Sender: TObject; var NewWidth,
  NewHeight: Integer; var Resize: Boolean);
begin
  if (NewWidth<300)  then
    NewWidth:= 300;
  if (NewHeight<150) then
    NewHeight:= 150;
end;


procedure TaMain.IndicatorMouseMove(Sender: TObject; Shift: TShiftState; X,
  Y: Integer);
var
  i, total: word;
begin
  total:= 0;
  For i:=1 to Devs.Count do
  if TDev(Devs).GetConnect then
    inc(total);
  TControl(Sender).Hint:=
    Format('На связи #%d из #%d приборов С2000-ПП', [total, Devs.Count]);
end;


procedure TaMain.SetIndicator;
var
  i, total: word;
begin
  total:= 0;
  For i:=1 to Devs.Count do
  if TDev(Devs).GetConnect then
    inc(total);

  with Indicator.Brush do
  if total = 0 then
    Color:= clRed
  else if total < Devs.Count then
    Color:= clYellow
  else
    Color:= clLime;
end;




initialization
  Lines:= TList.Create;
  Devs:= TList.Create;
  Event[1]:= 'Восстановление сети 220В';
  Event[2]:= 'Авария сети 220В';
  Event[3]:= 'Тревога проникновения';
  Event[4]:= 'Помеха';
  Event[5]:= 'Реакция оператора';
  Event[6]:= 'Помеха устранена';
  Event[9]:= 'Активация УДП';
  Event[10]:= 'Восстановление УДП';
  Event[17]:= 'Неудачное взятие';
  Event[18]:= 'Предъявлен код принуждения';
  Event[19]:= 'Тест извещателя';
  Event[20]:= 'Пожарное тестирование';
  Event[21]:= 'Выключение пожарного тестирования';
  Event[22]:= 'Восстановление контроля';
  Event[23]:= 'Задержка взятия';
  Event[24]:= 'Взятие зоны охраны';
  Event[25]:= 'Доступ закрыт';
  Event[26]:= 'Доступ отклонен';
  Event[27]:= 'Дверь взломана';
  Event[28]:= 'Доступ предоставлен';
  Event[29]:= 'Запрет доступа';
  Event[30]:= 'Восстановление доступ';
  Event[31]:= 'Восстановление целостности двери';
  Event[32]:= 'Проход';
  Event[33]:= 'Дверь заблокирована';
  Event[34]:= 'Идентификация';
  Event[35]:= 'Восстановление технологического ШС';
  Event[36]:= 'Нарушение технологического ШС';
  Event[37]:= 'Тревога пожарного ШС';
  Event[38]:= 'Нарушение 2 техн. ШС';
  Event[39]:= 'Пожарное оборудование в норме';
  Event[40]:= 'Тревога 2 пожарного ШС';
  Event[41]:= 'Неисправность пожарного оборудования';
  Event[42]:= 'Нестандартное оборудование';
  Event[44]:= 'Внимание! Опастность пожара';
  Event[45]:= 'Обрыв шлейфа';
  Event[46]:= 'Обрыв ДПЛС';
  Event[47]:= 'Восстановление ДПЛС';
  Event[58]:= 'Тихая тревога';
  Event[67]:= 'Изменение даты';
  Event[69]:= 'Журнал заполнен';
  Event[70]:= 'Журнал переполнен';
  Event[71]:= 'Понижение уровня';
  Event[72]:= 'Уровень в норме';
  Event[73]:= 'Изменение времени';
  Event[74]:= 'Повышение уровня';
  Event[75]:= 'Аварийное повышение уровня';
  Event[76]:= 'Повышение температуры';
  Event[77]:= 'Аварийное понижение уровня';
  Event[78]:= 'Температура в норме';
  Event[79]:= 'Тревога затопления';
  Event[80]:= 'Восстановление датчика затопления';
  Event[82]:= 'Неисправность термометра';
  Event[83]:= 'Восстановление термометра';
  Event[84]:= 'Локальное программирование';
  Event[90]:= 'Неисправность телефонной линии';
  Event[91]:= 'Восстановление телефонной линии';
  Event[94]:= 'Нагрев калорифера';
  Event[95]:= 'Угроза охлаждения';
  Event[96]:= 'Угроза замерзания';
  Event[97]:= 'Перегрев обратной воды';
  Event[98]:= 'Загрязнение воздушного фильтра';
  Event[99]:= 'Отказ вентилятора';
  Event[100]:= 'Лето-день';
  Event[101]:= 'Лето-ночь';
  Event[102]:= 'Зима-день';
  Event[103]:= 'Лето-ночь';
  Event[109]:= 'Снятие ШС';
  Event[110]:= 'Сброс тревоги';
  Event[117]:= 'Восстановление снятой зоны';
  Event[118]:= 'Тревога зоны';
  Event[119]:= 'Нарушение снятой зоны';
  Event[121]:= 'Обрыв цепи выхода (реле)';
  Event[122]:= 'Короткое замыкание цепи выхода (реле)';
  Event[123]:= 'Восстановление цепи выхода (реле)';
  Event[126]:= 'Отключение выхода (реле)';
  Event[127]:= 'Подключение выхода (реле)';
  Event[128]:= 'Изменение состояния выхода (включение/выключение реле)';
  Event[130]:= 'Включение насоса';
  Event[131]:= 'Выключение насоса';
  Event[135]:= 'Ошибка при автоматическом тестировании';
  Event[136]:= 'Восстановление напряжения питания';
  Event[137]:= 'Срабатывание цепи пуска';
  Event[138]:= 'Отказ цепи пуска';
  Event[139]:= 'Неудачный пуск ПТ';
  Event[140]:= 'Ручной тест';
  Event[141]:= 'Задержка пуска АУП';
  Event[142]:= 'Автоматика выключена';
  Event[143]:= 'Отмена пуска АУП';
  Event[144]:= 'Тушение';
  Event[145]:= 'Аварийный пуск АУП';
  Event[146]:= 'Пуск АУП';
  Event[147]:= 'Блокировка пуска АУП';
  Event[148]:= 'Автоматика АУП включена';
  Event[149]:= 'Тревога взлома';
  Event[150]:= 'Пуск речевого оповещания';
  Event[151]:= 'Сброс пуска речевого оповещания';
  Event[152]:= 'Восстановление зоны контроля взлома';
  Event[153]:= 'ИУ в рабочем состоянии';
  Event[154]:= 'ИУ в исходном состоянии';
  Event[155]:= 'Отказ ИУ';
  Event[156]:= 'Ошибка ИУ';
  Event[158]:= 'Восстановление внутренней зоны';
  Event[159]:= 'Задержка пуска РО';
  Event[161]:= 'Останов задержки пуска АУП';
  Event[165]:= 'Ошибка параметров ШС';
  Event[172]:= 'Включение принтера';
  Event[173]:= 'Выключение принтера';
  Event[187]:= 'ШС отключен (Потеря связи)';
  Event[188]:= 'ШС подключен (Восстановление связи)';
  Event[189]:= 'Потеря связи по ветви ДПЛС1';
  Event[190]:= 'Потеря связи по ветви ДПЛС2';
  Event[191]:= 'Восстановление связи по ветви ДПЛС1';
  Event[192]:= 'Отключение выходного напряжения';
  Event[193]:= 'Подключение выходного напряжения';
  Event[194]:= 'Перегрузка источника питания';
  Event[195]:= 'Перегрузка источника устранена';
  Event[196]:= 'Неисправность ЗУ';
  Event[197]:= 'Восстановление ЗУ';
  Event[198]:= 'Неисправность источника питания';
  Event[199]:= 'Восстановление источника питания';
  Event[200]:= 'Восстановление батареи';
  Event[201]:= 'Восстановление связи по ветви ДПЛС2';
  Event[202]:= 'Неисправность батареи';
  Event[203]:= 'Сброс сторожевого таймера';
  Event[204]:= 'Требуется обслуживание';
  Event[205]:= 'Ошибка теста АКБ';
  Event[206]:= 'Понижение температуры';
  Event[211]:= 'Батарея разряжена';
  Event[212]:= 'Разряд резервной батареи';
  Event[213]:= 'Восстановление резервной батареи';
  Event[214]:= 'Короткое замыкание';
  Event[215]:= 'Короткое замыкание ДПЛС';
  Event[216]:= 'Сработка датчика';
  Event[217]:= 'Отключение ветви интерфейса RS-485';
  Event[218]:= 'Восстановление ветви интерфейса RS-485';
  Event[219]:= 'Доступ открыт';
  Event[220]:= 'Срабатывание СДУ';
  Event[221]:= 'Отказ СДУ';
  Event[222]:= 'Авария ДПЛС';
  Event[223]:= 'Отметка наряда';
  Event[224]:= 'Некорректный ответ устройства в ДПЛС';
  Event[225]:= 'Неустойчивый ответ устройства в ДПЛС';
  Event[237]:= 'Раздел снят по принуждению';
  Event[238]:= 'Смена дежурства';
  Event[241]:= 'Взятие раздела';
  Event[242]:= 'Снятие раздела';
  Event[243]:= 'Удаленный запрос на взятие';
  Event[244]:= 'Удаленный запрос на снятие';
  Event[245]:= 'Удаленный запрос доступа';
  Event[246]:= 'Неверный пароль';
  Event[247]:= 'Неверный раздел';
  Event[248]:= 'Превышение полномочий';
  Event[249]:= 'Программирование (произошло изменение параметров конфигарации)';
  Event[250]:= 'Потерян контакт с устройством';
  Event[251]:= 'Восстановлен контакт с прибором';
  Event[252]:= 'Подмена прибора';
  Event[253]:= 'Включение пульта С2000';
  Event[254]:= 'Отметка даты';
  Event[255]:= 'Отметка времени';
  Event[265]:= 'Два пожара';
  Event[270]:= 'Доступ предоставлен (по кнопке)';
  Event[271]:= 'Проход (по кнопке)';
  Event[272]:= 'Запрет доступа (по кнопке)';
  Event[280]:= 'Взятие группы разделов';
  Event[281]:= 'Снятие группы разделов';
  Event[311]:= 'Включить';
  Event[312]:= 'Выключить';
  Event[313]:= 'Включить на время';
  Event[314]:= 'Выключить на время';
  Event[315]:= 'Мигать из состояния выключено';
  Event[316]:= 'Мигатьиз состояния включено';
  Event[317]:= 'Мигать из состояния выключено на время';
  Event[318]:= 'Мигать из состояния включено на время';
  Event[319]:= 'Лампа';
  Event[320]:= 'ПЦН';
  Event[321]:= 'АСПТ';
  Event[322]:= 'Сирена';
  Event[323]:= 'Пожарный ПЦН';
  Event[324]:= 'Выход неисправности';
  Event[325]:= 'Пожарная лампа';
  Event[326]:= 'Старая тактика ПЦН';
  Event[327]:= 'Включить на время перед взятием';
  Event[328]:= 'Выключить на время перед взятием';
  Event[329]:= 'Включить на время при взятии';
  Event[330]:= 'Выключить на время при взятии';
  Event[331]:= 'Включить на время при снятии';
  Event[332]:= 'Выключить на время при снятии';
  Event[333]:= 'Включить на время при невзятии';
  Event[334]:= 'Выключить на время при невзятии';
  Event[335]:= 'Включить на время при нарушении технологического ШС';
  Event[336]:= 'Выключить на время при тушении технологического ШС';
  Event[337]:= 'Включить при снятии';
  Event[338]:= 'Выключить при снятии';
  Event[339]:= 'Включить при взятии';
  Event[340]:= 'Выключить при взятии';
  Event[341]:= 'Включить при нарушении технологического ШС';
  Event[342]:= 'Выключить при нарушении технологического ШС';
  Event[343]:= 'АСПТ-1';
  Event[344]:= 'АСПТ-А';
  Event[345]:= 'АСПТ-А1';
  Event[360]:= 'Запуск сценария управления';
  Event[380]:= 'Передано сообщение';
  Event[390]:= 'Запрос вкл. автоматики';
  Event[391]:= 'Запрос выкл. автоматики';
  Event[392]:= 'Запрос на пуск';
  Event[393]:= 'Запрос на сброс пожаротушения';
  Event[401]:= 'Включение реле';
  Event[402]:= 'Выключение реле';
  Event[403]:= 'Реле мигает 3';
  Event[404]:= 'Реле мигает 4';
  Event[405]:= 'Реле мигает 5';
  Event[406]:= 'Реле мигает 6';
  Event[407]:= 'Реле мигает 7';
  Event[408]:= 'Реле мигает 8';
  Event[409]:= 'Реле мигает 9';
  Event[440]:= 'Изменение состояния';

  RelayState[0]:= 'Выкл.';
  RelayState[1]:= 'Вкл.';
  OrionState[0]:= 'С2000-ПП не доступен';
  OrionState[1]:= 'С2000-ПП доступен';

END.



