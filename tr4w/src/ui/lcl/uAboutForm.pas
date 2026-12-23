unit uAboutForm;
{$I ..\..\tr4w.inc}

{
  THE ABOUT BOX, AS A DESIGNED LCL FORM.

  WHAT IT REPLACES.  A raw MessageBox showing a text constant from MainUnit
  (unreferenced once this form existed, deleted 2026-10-16), with the OpenGL
  "about" dialog (uAbout.pas, dialog 68) compiled out beside it behind
  a compile-time switch that was False for the life of this tree (deleted 2026-08-31,
  along with uAbout.pas, which no uses clause referenced).  So
  the operator saw a system message box with five lines of text in it.

  WHY BOTHER.  Three reasons, in order of weight:

  1. It is one of the last Win32 windows the program creates.  MessageBox does
     not exist off Windows, and docs/ROADMAP.md section 2 lists it among the
     calls that have to go.
  2. A message box cannot be edited by anyone.  This form opens in the Lazarus
     designer, which is the whole point of the .lfm rule (NY4I, 2026-08-22).
  3. The website line was TEXT in a message box.  Here it is a link the operator
     can click, through LCLIntf.OpenURL -- the cross-platform launcher, not
     ShellExecute.

  NO NEW ENGLISH STRINGS INVENTED.  The content is the same constants the message
  box composed -- version, date, server version, credits -- assembled at run time
  rather than typed into the .lfm, so a version bump does not have to be made in
  two places with one of them missed.
}

interface

uses
  Forms, StdCtrls, Controls, Classes;

type
  TfrmAbout = class(TForm)
    memAbout: TMemo;
    lblURL: TLabel;
    btnOK: TButton;
    procedure lblURLClick(Sender: TObject);
    procedure HandleShow(Sender: TObject);
  end;

{ Modal, and owned by nothing: the caller does not keep it.  Matches how the
  message box behaved -- open, read, close. }
procedure ShowAboutBox;

implementation

{$R *.lfm}

uses
  SysUtils,       // Format
  LCLIntf,        // OpenURL -- the cross-platform launcher
  uLCLFormHelpers,
  uEmbeddedTranslations,   // ActiveUILanguage -- is there a translator to credit
  uTR4WStrings,   // TC_TRANSLATION_* -- per-language, so they name the right person
  Version;        // TR4W_CURRENTVERSION and friends

const
  (* The site the label shows and the link opens is Version.TR4W_WEBSITE, the
    one spelling of it -- one name, so the two cannot disagree. *)

  (* WHO A MACHINE TRANSLATION IS CREDITED TO. A product name, so it is not
    itself translated. A catalogue that credits nobody was seeded by it; one
    whose credit NAMES it (fr, or zh_CN's 'Li Jia Wei BA4WI, LibreTranslate')
    gets the corrections line too. *)
  MACHINE_TRANSLATOR = 'LibreTranslate';

procedure TfrmAbout.lblURLClick(Sender: TObject);
begin
   // OpenURL, NOT ShellExecute: ShellExecute is Windows-only and is one of the
   // calls the platform lint counts down to zero.
   OpenURL(TR4W_WEBSITE);
end;

procedure TfrmAbout.HandleShow(Sender: TObject);
var
   author: string;
begin
   // BUILT HERE, not typed into the .lfm.  These are the same constants the
   // MessageBox composed; putting them in the designer would mean a version bump
   // had to be made in two places.
   memAbout.Lines.BeginUpdate;
   try
      memAbout.Lines.Clear;
      memAbout.Lines.Add(TR4W_CURRENTVERSION + ' - ' + TR4W_CURRENTVERSIONDATE);
      memAbout.Lines.Add('');
      memAbout.Lines.Add('(C) 2013 - 2026 TR4W Development Team');
      memAbout.Lines.Add('Original Win32 Port by Dmitriy Gulyaev UA4WLI (2006-2012)');
      memAbout.Lines.Add('Original TRLOG DOS (v 6.80) code by Larry Tyree N6TR');
      memAbout.Lines.Add('');
      memAbout.Lines.Add('TR4WSERVER version - ' + TR4WSERVER_CURRENTVERSION);
      memAbout.Lines.Add('');
      memAbout.Lines.Add('Current development team = N4AF, NY4I, Claude Code');
      memAbout.Lines.Add('');
      memAbout.Lines.Add('Online callsign lookup provided by hamdb.org');

      // THE TRANSLATOR, AND ONLY WHEN THERE IS ONE. An English run loads no
      // catalogue, so ActiveUILanguage is empty and this adds nothing -- the
      // English build credits nobody for translating it into English.
      //
      // The language and the sentence are per-language constants; es gives
      // 'Jose L. Rami EB2CYQ'. Name and callsign only -- never the email.
      //
      // THE AUTHOR COMES FROM THE CATALOGUE, NOT TC_TRANSLATION_AUTHOR: a
      // catalogue that names nobody leaves that resourcestring at its English
      // 'N4AF', which credited him for five machine translations (NY4I,
      // 2026-10-16). Nobody named means machine-seeded, so it says so, and
      // invites corrections. See uEmbeddedTranslations.ActiveTranslationAuthor.
      if ActiveUILanguage <> '' then
         begin
         author := ActiveTranslationAuthor;
         if author = '' then
            begin
            author := MACHINE_TRANSLATOR;
            end;
         memAbout.Lines.Add('');
         memAbout.Lines.Add(SysUtils.Format(TC_TRANSLATION_CREDIT,
                            [TC_TRANSLATION_LANGUAGE, author]));
         if Pos(MACHINE_TRANSLATOR, author) > 0 then
            begin
            memAbout.Lines.Add(TC_TRANSLATION_CORRECTIONS);
            end;
         end;
   finally
      memAbout.Lines.EndUpdate;
   end;

   lblURL.Caption := TR4W_WEBSITE;
end;

procedure ShowAboutBox;
var
   frm: TfrmAbout;
begin
   frm := TfrmAbout.Create(nil);
   try
      OwnFormByMainWindow(frm);
      frm.ShowModal;
   finally
      frm.Free;
   end;
end;

end.
