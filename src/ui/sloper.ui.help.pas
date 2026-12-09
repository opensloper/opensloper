{
  OpenSloper - parametric sewing pattern drafting
  Copyright (C) 2026 The OpenSloper authors

  This program is free software: you can redistribute it and/or modify
  it under the terms of the GNU General Public License as published by
  the Free Software Foundation, either version 3 of the License, or
  (at your option) any later version.

  This program is distributed in the hope that it will be useful,
  but WITHOUT ANY WARRANTY; without even the implied warranty of
  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
  GNU General Public License for more details.

  You should have received a copy of the GNU General Public License
  along with this program.  If not, see <https://www.gnu.org/licenses/>.
}

// Help → User Guide in the three apps: the offline copy of the site that the
// downloads ship, else the site on the web.
unit Sloper.UI.Help;

{$mode ObjFPC}{$H+}

interface

procedure ShowUserGuide;
// A page of the guide, by its folder under the guide (TourGuidePage), as a
// tour's tutorial page: the offline copy's, else the site's. Anchor, if not
// empty, names the heading to open it at
procedure ShowGuidePage(const Page: string; const Anchor: string = '');

resourcestring
  rsMenuUserGuide = '&User Guide';
  rsUserGuideFailed = 'Could not open the user guide in a web browser. It is at %s';

implementation

uses
  SysUtils, Dialogs, LCLIntf, URIParser, Sloper.Core.AppPaths, Sloper.Core.Version;

procedure ShowUserGuide;
var
  Page: string;
  Opened: boolean;
begin
  Page := TAppPaths.UserGuideFile;
  if Page <> '' then
    Opened := OpenDocument(Page)
  else
  begin
    Page := USER_GUIDE_URL;
    Opened := OpenURL(Page);
  end;
  if not Opened then
    MessageDlg(Format(rsUserGuideFailed, [Page]), mtError, [mbOK], 0);
end;

procedure ShowGuidePage(const Page: string; const Anchor: string = '');
var
  Address, Fragment: string;
  Opened: boolean;
begin
  Fragment := '';
  if Anchor <> '' then
    Fragment := '#' + Anchor;
  Address := TAppPaths.UserGuideFile;
  if Address <> '' then
  begin
    // The offline copy links its pages as folder/index.html
    Address := ConcatPaths([ExtractFileDir(Address), StringReplace(Page, '/', PathDelim, [rfReplaceAll]),
      ExtractFileName(Address)]);
    if not FileExists(Address) then
      Opened := OpenURL(USER_GUIDE_URL + Page + Fragment)
    // A file name cannot carry the heading; its file: address can, though
    // some systems drop it and open the page at its top
    else if Fragment <> '' then
      Opened := OpenURL(FilenameToURI(Address) + Fragment) or OpenDocument(Address)
    else
      Opened := OpenDocument(Address);
  end
  else
  begin
    Address := USER_GUIDE_URL + Page + Fragment;
    Opened := OpenURL(Address);
  end;
  if not Opened then
    MessageDlg(Format(rsUserGuideFailed, [Address]), mtError, [mbOK], 0);
end;

end.
