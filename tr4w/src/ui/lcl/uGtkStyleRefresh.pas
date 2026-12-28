unit uGtkStyleRefresh;

(* DROP THE LCL'S GTK2 STYLE CACHE WHEN GTK HAS REPLACED A STYLE UNDER IT.

  Lazarus's gtk2 interface (gtk2proc, StandardStyles) keeps the PGtkStyle of
  each of its hidden style widgets, without a reference, and never looks again.
  When GTK gives such a widget a new style the old one is detached, its drawing
  contexts are no longer valid, and the next paint that asks for a system colour
  faults in gdk_gc_get_values. Seen on a Raspberry Pi desktop (labwc, Xwayland,
  PiXtrix theme), Lazarus 4.8: every repaint of the setup wizard raised an
  access violation, and a core showed the button and window entries detached
  (attach_count 0) while their widgets held newer styles. WHAT MAKES GTK RESTYLE
  THEM IS NOT KNOWN.

  The cure used here is the LCL's own ReleaseAllStyles, which empties the cache
  so each style is looked up again when next asked for. Nothing here calls GTK;
  it compares two pointers per cached style.

  THIS IS A WORKAROUND FOR A DEFECT IN THE LCL. A paint that runs between the
  restyle and the next check can still fault.

  LINUX means gtk2 here: the Unix build links no other widgetset on Linux and
  defines no LCL widgetset symbol to test. Elsewhere this unit does nothing. *)

{$MODE Delphi}

interface

(* Clear the cache if it is out of date. aWhere names the caller in the log. *)
procedure RefreshStaleGtkStyles(const aWhere: string);

(* Check every time the application goes idle. Call once, after
  Application.Initialize. *)
procedure InstallGtkStyleRefresh;

implementation

{$IFDEF LINUX}
uses
   Forms, gtk2, gtk2def, gtk2proc,
   MainUnit, uAppLogger;   (* logger *)

type
   TIdleCheck = class
      class procedure Idle(Sender: TObject; var Done: Boolean);
   end;

function StaleStyleCount: integer;
var
   kind: TLazGtkStyle;
   cached: PStyleObject;
begin
   Result := 0;
   for kind := Low(TLazGtkStyle) to High(TLazGtkStyle) do
      begin
      cached := StandardStyles[kind];
      if (cached <> nil)         and
         (cached^.Widget <> nil) and
         (cached^.Style <> cached^.Widget^.style) then
         begin
         Inc(Result);
         end;
      end;
end;

procedure RefreshStaleGtkStyles(const aWhere: string);
var
   stale: integer;
   i: integer;
begin
   stale := StaleStyleCount;
   if stale = 0 then
      begin
      Exit;
      end;

   if logger <> nil then
      begin
      logger.Info('[GtkStyles] %d cached style(s) out of date at %s; clearing the cache',
                  [stale, aWhere]);
      end;
   ReleaseAllStyles;

   (* Anything already painted from the old cache is painted again. *)
   for i := 0 to Screen.CustomFormCount - 1 do
      begin
      Screen.CustomForms[i].Invalidate;
      end;
end;

class procedure TIdleCheck.Idle(Sender: TObject; var Done: Boolean);
begin
   RefreshStaleGtkStyles('idle');
end;

procedure InstallGtkStyleRefresh;
begin
   Application.AddOnIdleHandler(TIdleCheck.Idle);
   RefreshStaleGtkStyles('startup');
end;

{$ELSE}

procedure RefreshStaleGtkStyles(const aWhere: string);
begin
end;

procedure InstallGtkStyleRefresh;
begin
end;

{$ENDIF}

end.
