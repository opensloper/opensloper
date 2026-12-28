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

// The editor's methods with those of the Claude tabs, for the web engine. The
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
    FPatternSession, FLayoutSession: TAssistantSession;
  protected
    function DispatchMethod(const Method: string; Params: TJSONObject): TJSONData; override;
  public
    destructor Destroy; override;
  end;

implementation

uses
  SysUtils, StrUtils, Sloper.Assistant.Work;

function TAssistantEditorServer.DispatchMethod(const Method: string; Params: TJSONObject): TJSONData;
begin
  if StartsStr(ASSISTANT_METHOD_PREFIX, Method) then
  begin
    if not Assigned(FPatternSession) then
      FPatternSession := TAssistantSession.Create(TPatternWork.Create(Document), ASSISTANT_METHOD_PREFIX);
    Result := FPatternSession.Handle(Method, Params);
  end
  else if StartsStr(LAYOUT_ASSISTANT_METHOD_PREFIX, Method) then
  begin
    if not Assigned(FLayoutSession) then
      FLayoutSession := TAssistantSession.Create(TLayoutWork.Create(PublishServer.Document), LAYOUT_ASSISTANT_METHOD_PREFIX);
    Result := FLayoutSession.Handle(Method, Params);
  end
  else
    Result := inherited DispatchMethod(Method, Params);
end;

destructor TAssistantEditorServer.Destroy;
begin
  FreeAndNil(FPatternSession);
  FreeAndNil(FLayoutSession);
  inherited Destroy;
end;

end.
