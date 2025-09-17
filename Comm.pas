unit Comm;

interface
uses
  Classes, windows, Graphics,
  SharedBuffer,
  mmain;
  

type

  TComPort = class(TThread)
  protected
    o: Overlapped;
    onread: DWORD;
    mask: DWORD;
    stat: COMSTAT;
    error: DWORD;
    tCount: DWORD;
    trbuf: TBuf;
    //
    dcb : TDCB;
    procedure Execute; override;
    procedure Use;
    procedure DrawRead;
    procedure DrawWrite;
    procedure Print;
    function Parse(Value: byte): boolean;
  private
    h: DWORD;
    mes: string;

  public
    //c
    FOpened: boolean;
    FName: string;
    //wr
    pwBuf: ^TBuf;
    pwCount: ^Word;
    prBuf: ^TBuf;
    prCount: ^Word;
    rErrors: Word;
    Owner: pointer;
    //
    procedure Write;
    procedure Perfom;
    constructor Create (port, param: string);
  end;

  function GetCRC16(Buffer: array of byte; Number: byte): Word;
  function CRC16(Buffer: array of byte; Number: byte): Word;

implementation
uses
  SysUtils, Messages;




constructor TComPort.Create (port, param: string);
begin
  inherited Create(False);
  FOpened:= False;
  rErrors:= 0;
  o.hEvent:= CreateEvent(nil, true, false, nil);

  h:= CreateFile( PChar('\\.\' + port),
    GENERIC_READ or GENERIC_WRITE,
    0, nil, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, 0 );

  if (h = INVALID_HANDLE_VALUE) then
  begin
    aMain.Log( Format( 'Завершение работы... Ошибка открытия порта: %s !!!', [port] ) );
    aMain.Close;
  end
  else if not SetupComm(h, PORT_BUF_SIZE, PORT_BUF_SIZE) then
  begin
    aMain.Log( Format( 'Завершение работы... Ошибка открытия порта: %s !!!', [port] ) );
    aMain.Close;
  end
  else begin
    FName:= port;
    FOpened:= True;
    aMain.Log('Открыт порт ' + port );
    //
    GetCommState(h, dcb);
    BuildCommDCB(PChar(param), dcb);
    SetCommState(h, dcb);
    SetCommMask(h, EV_RXCHAR or EV_ERR or EV_TXEMPTY);
    PurgeComm(h, PURGE_TXABORT + PURGE_TXCLEAR + PURGE_RXABORT + PURGE_RXCLEAR);
  end;
end;


procedure TComPort.DrawWrite;
begin
  TRY
    if GraphicScannerHandle>0 then
      DrawGraphicScanner(pwBuf^, pwCount^, clRed);
  EXCEPT
    aMain.Log('WThread.DrawWrite');
  END;
end;


procedure TComPort.DrawRead;
begin
  TRY
    if GraphicScannerHandle>0 then
      DrawGraphicScanner(trbuf, tCount, clLime);
  EXCEPT
    aMain.Log('RThread.DrawReceiveCom');
  END;
end;


procedure TComPort.Print;
begin
  aMain.Log('Com >> ' + mes);
end;


procedure TComPort.Write;
var
  i: DWORD;


begin
  TRY
    Synchronize(DrawWrite);
    //
    i:= 0;
    ClearCommError(h, error, @stat);
    if(WriteFile(h, pwBuf^, pwCount^, i, @o)=false) then
    if GetLastError<>ERROR_IO_PENDING then
    begin
      mes:= Format('GetLastError(%d)', [GetLastError]);
      Raise Exception.Create(mes);
    end;
    //
  EXCEPT
    On E: Exception do
    begin
      aMain.Log( Format( 'Заверение работы!!! Ошибка записи в порт: %s', [E.Message] ) );
      PostMessage(aMain.Handle, WM_QUIT, 0, 0);
    end;
  END;

end;

//----------------------------------------------------------------------------
procedure TComPort.Execute;
begin
  TRY
    while true do
    begin
      //
      sleep(1);
      ClearCommError(h, error, @stat);
      if WaitCommEvent(h, mask, @o) then
      begin
        mes:='Front='+inttostr(mask);
        Synchronize(Print);
        Use;
      end

      else
      begin
        if GetLastError<>ERROR_IO_PENDING then
        begin
          mes:= Format('GetLastError(%d)', [GetLastError]);
          //Raise Exception.Create(mes);    /// !!!   Н У Ж Н О
        end;
        if WaitForSingleObject(o.hEvent, INFINITE) = WAIT_OBJECT_0 then
        begin
          Use;
          ResetEvent(o.hEvent);
          mes:= 'background M=' + IntToStr(mask);
          //Synchronize(Print);
        end;
      end;
     //
    end; //while

  EXCEPT
    On E: Exception do
    begin
      aMain.Log( Format( 'Заверение работы!!! Ошибка чтения порта: %s', [E.Message] ) );
      PostMessage(aMain.Handle, WM_QUIT, 0, 0);
    end;
  END;
end;

//----------------------------------------------------------------------------
procedure TComPort.Use();
var
  i: word;
  IsRecv: boolean;
    
begin
  
  if((mask and EV_ERR)>0) then
  begin
    ClearCommError(h, error, @stat);
    Inc(rErrors);
    PurgeComm(h, PURGE_RXABORT);
    aMain.Log('rErrors=' + inttostr(rErrors));
  end;

  if((mask and EV_RX80FULL)>0) then
  begin
    mes:= 'EV_RX80FULL'; Synchronize(Print);
  end;

  if((mask and EV_RXCHAR)>0) then
  begin
    ClearCommError(h, error, @stat);
    if (ReadFile(h, trbuf, stat.cbInQue, tCount, @o) = False) then
    begin
      mes:= Format('%x-%x-%x-%x-%x-%x', [trbuf[0], trbuf[1], trbuf[2], trbuf[3], trbuf[4], trbuf[5] ]);      mes:= Format('!ReadFile (%d, %d, %s)', [stat.cbInQue, tCount, mes]);
      //Synchronize(Print);
    end
    else
    begin
      mes:= Format('%x-%x-%x-%x-%x-%x', [trbuf[0], trbuf[1], trbuf[2], trbuf[3], trbuf[4], trbuf[5] ]);      mes:= Format('!ReadFile (%d, %d, %s)', [stat.cbInQue, tCount, mes]);      mes:= Format('!ReadFile (%d, %d, %s)', [stat.cbInQue, tCount, mes]);
      //Synchronize(Print);
    end;

    Synchronize(DrawRead);
    IsRecv:= False;
    for i:= 1 to tCount do
      if Parse(trbuf[i-1]) then
        IsRecv:= True;

    if IsRecv then
    begin
      TLine(Owner).Sended:= False;
    end;
  end; //EV_RXCHAR
end;



function TComPort.Parse(Value: byte): boolean;

  procedure DebugString2;
  var
    i: word;
  begin
    mes:= Format('Прием rCount(%d) >> ',
      [prCount^] );
    for i:=1 to prCount^ do
      mes:= mes + IntToHex(prBuf^[i-1], 2);
  end;


var
  crc: word;

begin
  Result:= False;
  prBuf^[prCount^]:= Value;
  inc(prCount^);

  if ExistDebugKey('RBUF') then
  begin
    DebugString2; Synchronize(Print);
  end;

  case prCount^ of

    0, 1:
    begin
      if pwBuf^[0] <> prBuf^[0] then
        prCount^:= 0;
    end;

    2:
    begin
      if pwBuf^[1] <> (prBuf^[1] and $7F) then
        prCount^:= 0;
    end;

    3,4:;

    else begin
      crc:= CRC16(prBuf^, prCount^ - 2);
      if (prBuf^[prCount^ - 2] = hi(crc)) and
         (prBuf^[prCount^ - 1] = lo(crc)) then
      begin
        Synchronize(Perfom);
        Result:= True;
      end;
    end;

  end; //case

end;


procedure TComPort.Perfom;
begin
  //ReadBCPTelegram;
  //aMain.SetOnline(1);
end;


//**Original Code from Sky devil**
function GetCRC16(Buffer: array of byte; Number: byte): Word;
var
  crc: word;
  Mask: word;
  i: Integer;
  j: Integer;
begin
  crc:= $FFFF;
  for i:= 1 to Number do
  begin
    crc:= crc xor Buffer[i-1];
    for j:= 1 to 8 do
    begin
      Mask:= 0;
      if ((crc / 2) <> (crc div 2)) then
        Mask:= $A001;
      crc:= (crc div 2) and $7FFF;
      crc:= crc xor Mask;
    end;
  end;
  Result:= ((crc and $FF) shl 8) + (crc shr 8);
end;


function CRC16(Buffer: array of byte; Number: byte): Word;
const
  ArrayCRCHi : array [0..255] of byte = (
    $00, $C1, $81, $40, $01, $C0, $80, $41, $01, $C0,
    $80, $41, $00, $C1, $81, $40, $01, $C0, $80, $41,
    $00, $C1, $81, $40, $00, $C1, $81, $40, $01, $C0,
    $80, $41, $01, $C0, $80, $41, $00, $C1, $81, $40,
    $00, $C1, $81, $40, $01, $C0, $80, $41, $00, $C1,
    $81, $40, $01, $C0, $80, $41, $01, $C0, $80, $41,
    $00, $C1, $81, $40, $01, $C0, $80, $41, $00, $C1,
    $81, $40, $00, $C1, $81, $40, $01, $C0, $80, $41,
    $00, $C1, $81, $40, $01, $C0, $80, $41, $01, $C0,
    $80, $41, $00, $C1, $81, $40, $00, $C1, $81, $40,
    $01, $C0, $80, $41, $01, $C0, $80, $41, $00, $C1,
    $81, $40, $01, $C0, $80, $41, $00, $C1, $81, $40,
    $00, $C1, $81, $40, $01, $C0, $80, $41, $01, $C0,
    $80, $41, $00, $C1, $81, $40, $00, $C1, $81, $40,
    $01, $C0, $80, $41, $00, $C1, $81, $40, $01, $C0,
    $80, $41, $01, $C0, $80, $41, $00, $C1, $81, $40,
    $00, $C1, $81, $40, $01, $C0, $80, $41, $01, $C0,
    $80, $41, $00, $C1, $81, $40, $01, $C0, $80, $41,
    $00, $C1, $81, $40, $00, $C1, $81, $40, $01, $C0,
    $80, $41, $00, $C1, $81, $40, $01, $C0, $80, $41,
    $01, $C0, $80, $41, $00, $C1, $81, $40, $01, $C0,
    $80, $41, $00, $C1, $81, $40, $00, $C1, $81, $40,
    $01, $C0, $80, $41, $01, $C0, $80, $41, $00, $C1,
    $81, $40, $00, $C1, $81, $40, $01, $C0, $80, $41,
    $00, $C1, $81, $40, $01, $C0, $80, $41, $01, $C0,
    $80, $41, $00, $C1, $81, $40);
  ArrayCRCLo : array [0..255] of byte = (
    $00, $C0, $C1, $01, $C3, $03, $02, $C2, $C6, $06,
    $07, $C7, $05, $C5, $C4, $04, $CC, $0C, $0D, $CD,
    $0F, $CF, $CE, $0E, $0A, $CA, $CB, $0B, $C9, $09,
    $08, $C8, $D8, $18, $19, $D9, $1B, $DB, $DA, $1A,
    $1E, $DE, $DF, $1F, $DD, $1D, $1C, $DC, $14, $D4,
    $D5, $15, $D7, $17, $16, $D6, $D2, $12, $13, $D3,
    $11, $D1, $D0, $10, $F0, $30, $31, $F1, $33, $F3,
    $F2, $32, $36, $F6, $F7, $37, $F5, $35, $34, $F4,
    $3C, $FC, $FD, $3D, $FF, $3F, $3E, $FE, $FA, $3A,
    $3B, $FB, $39, $F9, $F8, $38, $28, $E8, $E9, $29,
    $EB, $2B, $2A, $EA, $EE, $2E, $2F, $EF, $2D, $ED,
    $EC, $2C, $E4, $24, $25, $E5, $27, $E7, $E6, $26,
    $22, $E2, $E3, $23, $E1, $21, $20, $E0, $A0, $60,
    $61, $A1, $63, $A3, $A2, $62, $66, $A6, $A7, $67,
    $A5, $65, $64, $A4, $6C, $AC, $AD, $6D, $AF, $6F,
    $6E, $AE, $AA, $6A, $6B, $AB, $69, $A9, $A8, $68,
    $78, $B8, $B9, $79, $BB, $7B, $7A, $BA, $BE, $7E,
    $7F, $BF, $7D, $BD, $BC, $7C, $B4, $74, $75, $B5,
    $77, $B7, $B6, $76, $72, $B2, $B3, $73, $B1, $71,
    $70, $B0, $50, $90, $91, $51, $93, $53, $52, $92,
    $96, $56, $57, $97, $55, $95, $94, $54, $9C, $5C,
    $5D, $9D, $5F, $9F, $9E, $5E, $5A, $9A, $9B, $5B,
    $99, $59, $58, $98, $88, $48, $49, $89, $4B, $8B,
    $8A, $4A, $4E, $8E, $8F, $4F, $8D, $4D, $4C, $8C,
    $44, $84, $85, $45, $87, $47, $46, $86, $82, $42,
    $43, $83, $41, $81, $80, $40);
var
  i, Index: integer;
  CRCHi, CRCLo: byte;
begin
  CRCHi:= $FF;
  CRCLo:= $FF;
  for i:=1 to Number do
  begin
    Index:= CRCHi xor Buffer[i-1];
    CRCHi:= CRCLo xor ArrayCRCHi[Index];
    CRCLo:= ArrayCRCLo[Index];
  end;
  result:= (CRCHi shl 8) or CRCLo;
end;









end.

