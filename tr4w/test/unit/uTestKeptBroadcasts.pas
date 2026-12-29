(*
  WHAT AN EDIT BROADCASTS, kept instead of sent: a contact destination and the QSO
  sinks, on this thread, from Create to Destroy.
*)
unit uTestKeptBroadcasts;

{$I ..\..\src\tr4w.inc}

interface

uses
   uUDPBroadcastConfig;

type
   TKeptBroadcasts = class
   private
      FSaved: TUDPBroadcastConfig;
   public
      constructor Create;
      destructor Destroy; override;
   end;

var
   (* The last contact broadcast, and how many. *)
   GBroadcast: AnsiString = '';
   GBroadcasts: integer = 0;

implementation

uses
   uQsoDispatcher,
   uQsoSinks,          (* InstallQsoSinks *)
   uUDPBroadcaster;

procedure KeepBroadcast(const aAddress: string; const aPort: integer;
                        const aPayload: AnsiString);
begin
   GBroadcast := aPayload;
   Inc(GBroadcasts);
end;

constructor TKeptBroadcasts.Create;
var
   config: TUDPBroadcastConfig;
begin
   inherited Create;
   FSaved := UDPBroadcaster.Snapshot;
   config := TUDPBroadcastConfig.Create;
   try
      config.AddDestination('10.1.1.1', 12061, [usContact]);
      config.Enabled := True;
      UDPBroadcaster.Configure(config);
   finally
      config.Free;
   end;
   UDPBroadcaster.SetTransport(KeepBroadcast);
   QsoDispatcher.Synchronous := True;
   InstallQsoSinks;
   GBroadcast := '';
   GBroadcasts := 0;
end;

destructor TKeptBroadcasts.Destroy;
begin
   QsoDispatcher.Synchronous := False;
   UDPBroadcaster.SetTransport(nil);
   UDPBroadcaster.Configure(FSaved);
   FSaved.Free;
   inherited Destroy;
end;

end.
