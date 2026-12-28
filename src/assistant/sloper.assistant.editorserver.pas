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

// The editor's methods with those of the Claude tab, for the web engine. The
// API's own units do not know the assistant, so it is added here. No LCL
// dependency.
unit Sloper.Assistant.EditorServer;

{$mode ObjFPC}{$H+}

interface

uses
  fpjson, Sloper.API.EditorServer, Sloper.Assistant.Session;

type
  TAssistantEditorServer = class(TEditorApiServer)
  private
    FSession: TAssistantSession;
  protected
    function DispatchMethod(const Method: string; Params: TJSONObject): TJSONData; override;
  public
    destructor Destroy; override;
  end;

implementation

uses
  SysUtils, StrUtils;

function TAssistantEditorServer.DispatchMethod(const Method: string; Params: TJSONObject): TJSONData;
begin
  if not StartsStr(ASSISTANT_METHOD_PREFIX, Method) then
    Exit(inherited DispatchMethod(Method, Params));
  if not Assigned(FSession) then
    FSession := TAssistantSession.Create(Document);
  Result := FSession.Handle(Method, Params);
end;

destructor TAssistantEditorServer.Destroy;
begin
  FreeAndNil(FSession);
  inherited Destroy;
end;

end.
