unit uTestPstRotatorUdp;
{$I ..\..\src\tr4w.inc}

(*
   PINS THE PSTROTATOR READBACK LINK (uPstRotatorUdp) against a FAKE PSTROTATOR
   on loopback: a UDP socket that behaves the way PstRotator was MEASURED to on
   2026-12-06 -- it hears <PST>AZ?</PST> on its port and answers 'AZ:47' and a
   carriage return to that port + 1.

   - Test_LinkAsksAndHearsTheAnswer: the whole road.  RequestHeading puts the
     query on the wire (from a thread, never the caller's), the fake answers on
     port + 1, and LatestHeading has the number.  A link that bound the wrong
     port, or sent nothing, or never listened, fails here.
   - Test_NothingIsReadWithoutAReply: no reply, no reading -- a silent
     PstRotator must show a dash, not the last commanded heading.
   - Test_FreeingDoesNotWaitOnASilentOrBlockedPort: the link can be freed at
     once whether PstRotator never answers or another program holds the port,
     so changing the rotator definition cannot hang the UI.
   - Test_EndpointRule: a host, and a port whose successor is a port.
*)

interface

uses
   SysUtils, Classes, IdUDPClient, IdGlobal, uTR4WTestFramework, uRotatorBase,
   uRotatorRegistry, uPstRotatorUdp;

type
   TPstRotatorUdpTests = class(TTestCase)
   protected
      procedure Test_LinkAsksAndHearsTheAnswer;
      procedure Test_NothingIsReadWithoutAReply;
      procedure Test_FreeingDoesNotWaitOnASilentOrBlockedPort;
      procedure Test_EndpointRule;
   public
      procedure RunAllTests; override;
   end;

implementation

const
   (* High and unlikely to be taken; the fake listens on FAKE_PORT and the link
     on FAKE_PORT + 1, exactly as PstRotator's own pair does. *)
   FAKE_PORT = 38150;
   QUERY = '<PST>AZ?</PST>';

procedure TPstRotatorUdpTests.Test_LinkAsksAndHearsTheAnswer;
var
   fake: TIdUDPClient;
   rotator: TRotatorBase;
   link: TPstRotatorUdpLink;
   buffer: TIdBytes;
   got, heading: integer;
   tick: QWord;
   i: integer;
   heard: boolean;
begin
   BeginTest('Test_LinkAsksAndHearsTheAnswer');
   rotator := CreateRotator('PSTROTATOR', nil);
   fake := TIdUDPClient.Create(nil);
   link := nil;
   try
      fake.BoundPort := FAKE_PORT;
      fake.ReceiveTimeout := 3000;
      fake.Active := True;       // bind now, so the query cannot arrive unheard
      link := TPstRotatorUdpLink.Create('127.0.0.1', FAKE_PORT, QUERY,
                                        rotator.ParseHeadingReply);
      link.RequestHeading;

      SetLength(buffer, 512);   // ReceiveBuffer reads at most Length(buffer) bytes
      got := fake.ReceiveBuffer(buffer, 3000);
      CheckTrue(got > 0, 'the fake PstRotator heard something');
      CheckEquals(QUERY, BytesToString(buffer, 0, got), 'and it was the AZ query');

      fake.SendBuffer('127.0.0.1', FAKE_PORT + 1, ToBytes('AZ:47' + #13));
      heard := False;
      for i := 1 to 150 do
         begin
         if link.LatestHeading(heading, tick) then
            begin
            heard := True;
            Break;
            end;
         Sleep(20);
         end;
      CheckTrue(heard, 'the link took the answer from port + 1');
      CheckEquals(47, heading, 'AZ:47 is 47 degrees');
   finally
      link.Free;
      fake.Free;
      rotator.Free;
   end;
end;

procedure TPstRotatorUdpTests.Test_NothingIsReadWithoutAReply;
var
   rotator: TRotatorBase;
   link: TPstRotatorUdpLink;
   heading: integer;
   tick: QWord;
begin
   BeginTest('Test_NothingIsReadWithoutAReply');
   rotator := CreateRotator('PSTROTATOR', nil);
   link := TPstRotatorUdpLink.Create('127.0.0.1', FAKE_PORT + 10, QUERY,
                                     rotator.ParseHeadingReply);
   try
      link.RequestHeading;
      Sleep(400);
      CheckFalse(link.LatestHeading(heading, tick),
                 'no reply: no reading, so the window shows a dash');
   finally
      link.Free;
      rotator.Free;
   end;
end;

procedure TPstRotatorUdpTests.Test_FreeingDoesNotWaitOnASilentOrBlockedPort;
var
   rotator: TRotatorBase;
   link: TPstRotatorUdpLink;
   holder: TIdUDPClient;
   started: QWord;
begin
   BeginTest('Test_FreeingDoesNotWaitOnASilentOrBlockedPort');
   rotator := CreateRotator('PSTROTATOR', nil);
   try
      // 1. Silent PstRotator.
      link := TPstRotatorUdpLink.Create('127.0.0.1', FAKE_PORT + 20, QUERY,
                                        rotator.ParseHeadingReply);
      Sleep(100);
      started := GetTickCount64;
      link.Free;
      Check(GetTickCount64 - started < 1500,
            'a link waiting on a silent PstRotator was freed in ' +
            IntToStr(GetTickCount64 - started) + ' ms');

      // 2. Another program holds port + 1: the link cannot bind and retries.
      holder := TIdUDPClient.Create(nil);
      try
         holder.BoundPort := FAKE_PORT + 31;
         holder.Active := True;
         link := TPstRotatorUdpLink.Create('127.0.0.1', FAKE_PORT + 30, QUERY,
                                           rotator.ParseHeadingReply);
         Sleep(300);
         started := GetTickCount64;
         link.Free;
         Check(GetTickCount64 - started < 1500,
               'a link that could not bind was freed in ' +
               IntToStr(GetTickCount64 - started) + ' ms, not after its retry wait');
      finally
         holder.Free;
      end;
   finally
      rotator.Free;
   end;
end;

procedure TPstRotatorUdpTests.Test_EndpointRule;
begin
   BeginTest('Test_EndpointRule');
   CheckTrue(PstRotatorUdpEndpointIsValid('127.0.0.1', 12000), 'the usual');
   CheckFalse(PstRotatorUdpEndpointIsValid('', 12000), 'no host');
   CheckFalse(PstRotatorUdpEndpointIsValid('  ', 12000), 'a blank host');
   CheckFalse(PstRotatorUdpEndpointIsValid('127.0.0.1', 0), 'port 0');
   CheckFalse(PstRotatorUdpEndpointIsValid('127.0.0.1', 65535), 'port + 1 would be 65536');
   CheckTrue(PstRotatorUdpEndpointIsValid('127.0.0.1', 65534), 'port + 1 is 65535');
end;

procedure TPstRotatorUdpTests.RunAllTests;
begin
   Test_LinkAsksAndHearsTheAnswer;
   Test_NothingIsReadWithoutAReply;
   Test_FreeingDoesNotWaitOnASilentOrBlockedPort;
   Test_EndpointRule;
end;

end.
