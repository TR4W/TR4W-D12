(* IS A CW MESSAGE THAT THE RADIO KEYS ITSELF OVER? (issue 590)

  Two things say so and neither is enough. The time worked out from its elements is not the
  radio's clock. And a radio with break-in goes to receive between the words and reports it:
  a K4 did, 2.2 s into a CQ of 11.6 (NY4I, 2026-12-29). So receive is believed when the text
  should have gone out, or when it lasts longer than any pause inside a message.

  Arithmetic only: no radio, no timer, no clock. *)
unit uCWMessageEnd;
{$I tr4w.inc}

interface

(* THE LONGEST PAUSE INSIDE A MESSAGE, in milliseconds: two word spaces, fourteen dits,
  because a message may have two spaces in a row. *)
function LongestCWPause(const aWPM: integer): QWord;

(* 0: the message is over. Otherwise the milliseconds until it is worth asking again. All
  times are GetTickCount64.

  aReceivingSince: when the radio went back to receive, 0 while it transmits.
  aTextEnd:        when the text should have been sent.
  aBusyUntil:      the same with the safety factor of the radio.

  Only for a radio that was seen transmitting this message; for one that reports nothing the
  busy timer alone decides. *)
function CWMessageNextLook(const aNow, aReceivingSince, aTextEnd, aBusyUntil: QWord;
                           const aPause: QWord): integer;

implementation

const
   (* A radio still transmitting this long after its message is not sending it: the
     footswitch is down, or its receive report was lost. *)
   LATE_RECEIVE_MS = 2000;

function LongestCWPause(const aWPM: integer): QWord;
const
   TWO_WORD_SPACES_AT_1_WPM = 14 * 1200;
begin
   Result := 0;
   if aWPM > 0 then
      begin
      Result := TWO_WORD_SPACES_AT_1_WPM div aWPM;
      end;
end;

function CWMessageNextLook(const aNow, aReceivingSince, aTextEnd, aBusyUntil: QWord;
                           const aPause: QWord): integer;
var
   lookAt: QWord;
begin
   if aReceivingSince = 0 then
      begin
      lookAt := aBusyUntil + LATE_RECEIVE_MS;
      end
   else
      begin
      lookAt := aReceivingSince + aPause;
      if aTextEnd < lookAt then
         begin
         lookAt := aTextEnd;
         end;
      end;
   Result := 0;
   if lookAt > aNow then
      begin
      Result := integer(lookAt - aNow);
      end;
end;

end.
