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

// The names of a Seamly2D or Valentina pattern as ours. Theirs may use any
// alphabet and tell a from A; ours are ASCII letters, digits and underscore,
// and a and A are the same name. No LCL dependency.
unit Sloper.Core.SeamlyNames;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

// Name in Latin letters: an accented letter without its accent, other alphabets
// by their sound. A letter with no match is left out, and any other character
// becomes an underscore; '' when no letter is left.
function LatinName(const Name: string): string;
// Each of the pattern's names as one of ours, all different. Names that can stay
// do, whatever their order; the others are written in Latin letters and take the
// next free number when that is taken. Fallback is the name for one with no
// letter we can write.
function ImportedNames(const Names: TStringArray; const Fallback: string): TStringArray;

implementation

uses
  Sloper.Core.FileLimits, Sloper.Core.NameIndex, Sloper.Core.Names;

type
  TLetter = record
    Code: word;
    Latin: string[4];
  end;

const
  // U+00C0 to U+024F as the letters they are based on; ? for one that has none
  LATIN_LETTERS =
    'AAAAAA?CEEEEIIII?NOOOOO?OUUUUY??aaaaaa?ceeeeiiii?nooooo?ouuuuy?y' +
    'AaAaAaCcCcCcCcDdDdEeEeEeEeEeGgGgGgGgHhHhIiIiIiIiI???JjKk?LlLlLlL' +
    'lLlNnNnNn???OoOoOo??RrRrRrSsSsSsSsTtTtTtUuUuUuUuUuUuWwYyYZzZzZz?' +
    'bBBb???Cc?DDd????FfG???IKkl??NnOOo??Pp?????tTtTUu?VYyZz?????????' +
    '?????D??L??N?AaIiOoUuUuUuUuUu?AaAa??GgGgKkOoOo??j?D?Gg??NnAa??Oo' +
    'AaAaEeEeIiIiOoOoRrRrUuUuSsTt??HhNd??ZzAaEeOoOoOoOoYylnt???ACcLTs' +
    'z??B??EeJj?qRrYy';
  // U+1E00 to U+1EFF, some of which Vietnamese uses
  MORE_LATIN_LETTERS =
    'AaBbBbBbCcDdDdDdDdDdEeEeEeEeEeFfGgHhHhHhHhHhIiIiKkKkKkLlLlLlLlMm' +
    'MmMmNnNnNnNnOoOoOoOoPpPpRrRrRrRrSsSsSsSsSsTtTtTtTtUuUuUuUuUuVvVv' +
    'WwWwWwWwWwXxXxYyZzZzZzhtwya?????AaAaAaAaAaAaAaAaAaAaAaAaEeEeEeEe' +
    'EeEeEeEeIiIiOoOoOoOoOoOoOoOoOoOoOoOoUuUuUuUuUuUuUuYyYyYyYy????Yy';
  // Letters written with several, and the Greek, Cyrillic and Armenian ones, in order of
  // their codes. The Cyrillic signs that only soften or harden have none.
  LETTERS: array[0..345] of TLetter = (
    (Code: $00C6; Latin: 'AE'), (Code: $00D0; Latin: 'D'), (Code: $00DE; Latin: 'Th'), (Code: $00DF; Latin: 'ss'),
    (Code: $00E6; Latin: 'ae'), (Code: $00F0; Latin: 'd'), (Code: $00FE; Latin: 'th'), (Code: $0131; Latin: 'i'),
    (Code: $0132; Latin: 'IJ'), (Code: $0133; Latin: 'ij'), (Code: $0138; Latin: 'k'), (Code: $0149; Latin: 'n'),
    (Code: $014A; Latin: 'Ng'), (Code: $014B; Latin: 'ng'), (Code: $0152; Latin: 'OE'), (Code: $0153; Latin: 'oe'),
    (Code: $017F; Latin: 's'), (Code: $018F; Latin: 'E'), (Code: $01C4; Latin: 'DZ'), (Code: $01C5; Latin: 'Dz'),
    (Code: $01C6; Latin: 'dz'), (Code: $01C7; Latin: 'LJ'), (Code: $01C8; Latin: 'Lj'), (Code: $01C9; Latin: 'lj'),
    (Code: $01CA; Latin: 'NJ'), (Code: $01CB; Latin: 'Nj'), (Code: $01CC; Latin: 'nj'), (Code: $01F1; Latin: 'DZ'),
    (Code: $01F2; Latin: 'Dz'), (Code: $01F3; Latin: 'dz'), (Code: $0259; Latin: 'e'), (Code: $0386; Latin: 'A'),
    (Code: $0388; Latin: 'E'), (Code: $0389; Latin: 'I'), (Code: $038A; Latin: 'I'), (Code: $038C; Latin: 'O'),
    (Code: $038E; Latin: 'Y'), (Code: $038F; Latin: 'O'), (Code: $0390; Latin: 'i'), (Code: $0391; Latin: 'A'),
    (Code: $0392; Latin: 'B'), (Code: $0393; Latin: 'G'), (Code: $0394; Latin: 'D'), (Code: $0395; Latin: 'E'),
    (Code: $0396; Latin: 'Z'), (Code: $0397; Latin: 'I'), (Code: $0398; Latin: 'Th'), (Code: $0399; Latin: 'I'),
    (Code: $039A; Latin: 'K'), (Code: $039B; Latin: 'L'), (Code: $039C; Latin: 'M'), (Code: $039D; Latin: 'N'),
    (Code: $039E; Latin: 'X'), (Code: $039F; Latin: 'O'), (Code: $03A0; Latin: 'P'), (Code: $03A1; Latin: 'R'),
    (Code: $03A3; Latin: 'S'), (Code: $03A4; Latin: 'T'), (Code: $03A5; Latin: 'Y'), (Code: $03A6; Latin: 'F'),
    (Code: $03A7; Latin: 'Ch'), (Code: $03A8; Latin: 'Ps'), (Code: $03A9; Latin: 'O'), (Code: $03AA; Latin: 'I'),
    (Code: $03AB; Latin: 'Y'), (Code: $03AC; Latin: 'a'), (Code: $03AD; Latin: 'e'), (Code: $03AE; Latin: 'i'),
    (Code: $03AF; Latin: 'i'), (Code: $03B0; Latin: 'y'), (Code: $03B1; Latin: 'a'), (Code: $03B2; Latin: 'b'),
    (Code: $03B3; Latin: 'g'), (Code: $03B4; Latin: 'd'), (Code: $03B5; Latin: 'e'), (Code: $03B6; Latin: 'z'),
    (Code: $03B7; Latin: 'i'), (Code: $03B8; Latin: 'th'), (Code: $03B9; Latin: 'i'), (Code: $03BA; Latin: 'k'),
    (Code: $03BB; Latin: 'l'), (Code: $03BC; Latin: 'm'), (Code: $03BD; Latin: 'n'), (Code: $03BE; Latin: 'x'),
    (Code: $03BF; Latin: 'o'), (Code: $03C0; Latin: 'p'), (Code: $03C1; Latin: 'r'), (Code: $03C2; Latin: 's'),
    (Code: $03C3; Latin: 's'), (Code: $03C4; Latin: 't'), (Code: $03C5; Latin: 'y'), (Code: $03C6; Latin: 'f'),
    (Code: $03C7; Latin: 'ch'), (Code: $03C8; Latin: 'ps'), (Code: $03C9; Latin: 'o'), (Code: $03CA; Latin: 'i'),
    (Code: $03CB; Latin: 'y'), (Code: $03CC; Latin: 'o'), (Code: $03CD; Latin: 'y'), (Code: $03CE; Latin: 'o'),
    (Code: $0400; Latin: 'E'), (Code: $0401; Latin: 'E'), (Code: $0402; Latin: 'Dj'), (Code: $0403; Latin: 'Gj'),
    (Code: $0404; Latin: 'Ye'), (Code: $0405; Latin: 'Dz'), (Code: $0406; Latin: 'I'), (Code: $0407; Latin: 'Yi'),
    (Code: $0408; Latin: 'J'), (Code: $0409; Latin: 'Lj'), (Code: $040A; Latin: 'Nj'), (Code: $040B; Latin: 'C'),
    (Code: $040C; Latin: 'Kj'), (Code: $040D; Latin: 'I'), (Code: $040E; Latin: 'U'), (Code: $040F; Latin: 'Dzh'),
    (Code: $0410; Latin: 'A'), (Code: $0411; Latin: 'B'), (Code: $0412; Latin: 'V'), (Code: $0413; Latin: 'G'),
    (Code: $0414; Latin: 'D'), (Code: $0415; Latin: 'E'), (Code: $0416; Latin: 'Zh'), (Code: $0417; Latin: 'Z'),
    (Code: $0418; Latin: 'I'), (Code: $0419; Latin: 'Y'), (Code: $041A; Latin: 'K'), (Code: $041B; Latin: 'L'),
    (Code: $041C; Latin: 'M'), (Code: $041D; Latin: 'N'), (Code: $041E; Latin: 'O'), (Code: $041F; Latin: 'P'),
    (Code: $0420; Latin: 'R'), (Code: $0421; Latin: 'S'), (Code: $0422; Latin: 'T'), (Code: $0423; Latin: 'U'),
    (Code: $0424; Latin: 'F'), (Code: $0425; Latin: 'Kh'), (Code: $0426; Latin: 'Ts'), (Code: $0427; Latin: 'Ch'),
    (Code: $0428; Latin: 'Sh'), (Code: $0429; Latin: 'Shch'), (Code: $042A; Latin: ''), (Code: $042B; Latin: 'Y'),
    (Code: $042C; Latin: ''), (Code: $042D; Latin: 'E'), (Code: $042E; Latin: 'Yu'), (Code: $042F; Latin: 'Ya'),
    (Code: $0430; Latin: 'a'), (Code: $0431; Latin: 'b'), (Code: $0432; Latin: 'v'), (Code: $0433; Latin: 'g'),
    (Code: $0434; Latin: 'd'), (Code: $0435; Latin: 'e'), (Code: $0436; Latin: 'zh'), (Code: $0437; Latin: 'z'),
    (Code: $0438; Latin: 'i'), (Code: $0439; Latin: 'y'), (Code: $043A; Latin: 'k'), (Code: $043B; Latin: 'l'),
    (Code: $043C; Latin: 'm'), (Code: $043D; Latin: 'n'), (Code: $043E; Latin: 'o'), (Code: $043F; Latin: 'p'),
    (Code: $0440; Latin: 'r'), (Code: $0441; Latin: 's'), (Code: $0442; Latin: 't'), (Code: $0443; Latin: 'u'),
    (Code: $0444; Latin: 'f'), (Code: $0445; Latin: 'kh'), (Code: $0446; Latin: 'ts'), (Code: $0447; Latin: 'ch'),
    (Code: $0448; Latin: 'sh'), (Code: $0449; Latin: 'shch'), (Code: $044A; Latin: ''), (Code: $044B; Latin: 'y'),
    (Code: $044C; Latin: ''), (Code: $044D; Latin: 'e'), (Code: $044E; Latin: 'yu'), (Code: $044F; Latin: 'ya'),
    (Code: $0450; Latin: 'e'), (Code: $0451; Latin: 'e'), (Code: $0452; Latin: 'dj'), (Code: $0453; Latin: 'gj'),
    (Code: $0454; Latin: 'ye'), (Code: $0455; Latin: 'dz'), (Code: $0456; Latin: 'i'), (Code: $0457; Latin: 'yi'),
    (Code: $0458; Latin: 'j'), (Code: $0459; Latin: 'lj'), (Code: $045A; Latin: 'nj'), (Code: $045B; Latin: 'c'),
    (Code: $045C; Latin: 'kj'), (Code: $045D; Latin: 'i'), (Code: $045E; Latin: 'u'), (Code: $045F; Latin: 'dzh'),
    (Code: $0490; Latin: 'G'), (Code: $0491; Latin: 'g'), (Code: $0492; Latin: 'G'), (Code: $0493; Latin: 'g'),
    (Code: $0496; Latin: 'Zh'), (Code: $0497; Latin: 'zh'), (Code: $0498; Latin: 'Z'), (Code: $0499; Latin: 'z'),
    (Code: $049A; Latin: 'K'), (Code: $049B; Latin: 'k'), (Code: $049C; Latin: 'K'), (Code: $049D; Latin: 'k'),
    (Code: $04A0; Latin: 'K'), (Code: $04A1; Latin: 'k'), (Code: $04A2; Latin: 'N'), (Code: $04A3; Latin: 'n'),
    (Code: $04A4; Latin: 'Ng'), (Code: $04A5; Latin: 'ng'), (Code: $04AA; Latin: 'S'), (Code: $04AB; Latin: 's'),
    (Code: $04AE; Latin: 'U'), (Code: $04AF; Latin: 'u'), (Code: $04B0; Latin: 'U'), (Code: $04B1; Latin: 'u'),
    (Code: $04B2; Latin: 'Kh'), (Code: $04B3; Latin: 'kh'), (Code: $04B6; Latin: 'Ch'), (Code: $04B7; Latin: 'ch'),
    (Code: $04B8; Latin: 'Ch'), (Code: $04B9; Latin: 'ch'), (Code: $04BA; Latin: 'H'), (Code: $04BB; Latin: 'h'),
    (Code: $04C0; Latin: ''), (Code: $04C1; Latin: 'Zh'), (Code: $04C2; Latin: 'zh'), (Code: $04CF; Latin: ''),
    (Code: $04D0; Latin: 'A'), (Code: $04D1; Latin: 'a'), (Code: $04D2; Latin: 'A'), (Code: $04D3; Latin: 'a'),
    (Code: $04D6; Latin: 'E'), (Code: $04D7; Latin: 'e'), (Code: $04D8; Latin: 'A'), (Code: $04D9; Latin: 'a'),
    (Code: $04DA; Latin: 'A'), (Code: $04DB; Latin: 'a'), (Code: $04DC; Latin: 'Zh'), (Code: $04DD; Latin: 'zh'),
    (Code: $04DE; Latin: 'Z'), (Code: $04DF; Latin: 'z'), (Code: $04E2; Latin: 'I'), (Code: $04E3; Latin: 'i'),
    (Code: $04E4; Latin: 'I'), (Code: $04E5; Latin: 'i'), (Code: $04E6; Latin: 'O'), (Code: $04E7; Latin: 'o'),
    (Code: $04E8; Latin: 'O'), (Code: $04E9; Latin: 'o'), (Code: $04EA; Latin: 'O'), (Code: $04EB; Latin: 'o'),
    (Code: $04EC; Latin: 'E'), (Code: $04ED; Latin: 'e'), (Code: $04EE; Latin: 'U'), (Code: $04EF; Latin: 'u'),
    (Code: $04F0; Latin: 'U'), (Code: $04F1; Latin: 'u'), (Code: $04F2; Latin: 'U'), (Code: $04F3; Latin: 'u'),
    (Code: $04F4; Latin: 'Ch'), (Code: $04F5; Latin: 'ch'), (Code: $04F8; Latin: 'Y'), (Code: $04F9; Latin: 'y'),
    (Code: $0531; Latin: 'A'), (Code: $0532; Latin: 'B'), (Code: $0533; Latin: 'G'), (Code: $0534; Latin: 'D'),
    (Code: $0535; Latin: 'E'), (Code: $0536; Latin: 'Z'), (Code: $0537; Latin: 'E'), (Code: $0538; Latin: 'Y'),
    (Code: $0539; Latin: 'T'), (Code: $053A; Latin: 'Zh'), (Code: $053B; Latin: 'I'), (Code: $053C; Latin: 'L'),
    (Code: $053D; Latin: 'Kh'), (Code: $053E; Latin: 'Ts'), (Code: $053F; Latin: 'K'), (Code: $0540; Latin: 'H'),
    (Code: $0541; Latin: 'Dz'), (Code: $0542; Latin: 'Gh'), (Code: $0543; Latin: 'Ch'), (Code: $0544; Latin: 'M'),
    (Code: $0545; Latin: 'Y'), (Code: $0546; Latin: 'N'), (Code: $0547; Latin: 'Sh'), (Code: $0548; Latin: 'O'),
    (Code: $0549; Latin: 'Ch'), (Code: $054A; Latin: 'P'), (Code: $054B; Latin: 'J'), (Code: $054C; Latin: 'R'),
    (Code: $054D; Latin: 'S'), (Code: $054E; Latin: 'V'), (Code: $054F; Latin: 'T'), (Code: $0550; Latin: 'R'),
    (Code: $0551; Latin: 'Ts'), (Code: $0552; Latin: 'W'), (Code: $0553; Latin: 'P'), (Code: $0554; Latin: 'K'),
    (Code: $0555; Latin: 'O'), (Code: $0556; Latin: 'F'), (Code: $0561; Latin: 'a'), (Code: $0562; Latin: 'b'),
    (Code: $0563; Latin: 'g'), (Code: $0564; Latin: 'd'), (Code: $0565; Latin: 'e'), (Code: $0566; Latin: 'z'),
    (Code: $0567; Latin: 'e'), (Code: $0568; Latin: 'y'), (Code: $0569; Latin: 't'), (Code: $056A; Latin: 'zh'),
    (Code: $056B; Latin: 'i'), (Code: $056C; Latin: 'l'), (Code: $056D; Latin: 'kh'), (Code: $056E; Latin: 'ts'),
    (Code: $056F; Latin: 'k'), (Code: $0570; Latin: 'h'), (Code: $0571; Latin: 'dz'), (Code: $0572; Latin: 'gh'),
    (Code: $0573; Latin: 'ch'), (Code: $0574; Latin: 'm'), (Code: $0575; Latin: 'y'), (Code: $0576; Latin: 'n'),
    (Code: $0577; Latin: 'sh'), (Code: $0578; Latin: 'o'), (Code: $0579; Latin: 'ch'), (Code: $057A; Latin: 'p'),
    (Code: $057B; Latin: 'j'), (Code: $057C; Latin: 'r'), (Code: $057D; Latin: 's'), (Code: $057E; Latin: 'v'),
    (Code: $057F; Latin: 't'), (Code: $0580; Latin: 'r'), (Code: $0581; Latin: 'ts'), (Code: $0582; Latin: 'w'),
    (Code: $0583; Latin: 'p'), (Code: $0584; Latin: 'k'), (Code: $0585; Latin: 'o'), (Code: $0586; Latin: 'f'),
    (Code: $0587; Latin: 'ev'), (Code: $1E9E; Latin: 'SS'));

  NO_LETTER = '?';
  FIRST_LATIN = $00C0;
  FIRST_MORE_LATIN = $1E00;
  // Accents written as characters of their own, after the letter
  FIRST_ACCENT = $0300;
  LAST_ACCENT = $036F;
  FIRST_NOT_ASCII = $0080;

// In LETTERS, by halving; '' when it is not there
function ListedLetter(Code: word): string;
var
  First, Last, Middle: integer;
begin
  First := 0;
  Last := High(LETTERS);
  while First <= Last do
  begin
    Middle := (First + Last) div 2;
    if LETTERS[Middle].Code = Code then
      Exit(LETTERS[Middle].Latin);
    if LETTERS[Middle].Code < Code then
      First := Middle + 1
    else
      Last := Middle - 1;
  end;
  Result := '';
end;

function BaseLetter(const Letters: string; Offset: integer): string;
begin
  Result := '';
  if (Offset >= 0) and (Offset < Length(Letters)) and (Letters[Offset + 1] <> NO_LETTER) then
    Result := Letters[Offset + 1];
end;

function LatinLetters(Code: word): string;
begin
  Result := ListedLetter(Code);
  if Result = '' then
    Result := BaseLetter(LATIN_LETTERS, Code - FIRST_LATIN);
  if Result = '' then
    Result := BaseLetter(MORE_LATIN_LETTERS, Code - FIRST_MORE_LATIN);
end;

function LatinName(const Name: string): string;
var
  Character: widechar;
  Code: word;
  Written: char;
  HasLetter: boolean;
begin
  Result := '';
  HasLetter := False;
  for Character in UTF8Decode(Name) do
  begin
    Code := Ord(Character);
    if Code >= FIRST_NOT_ASCII then
    begin
      if (Code < FIRST_ACCENT) or (Code > LAST_ACCENT) then
        Result := Result + LatinLetters(Code);
    end
    else if char(Code) in ['A'..'Z', 'a'..'z', '0'..'9'] then
      Result := Result + char(Code)
    else
      Result := Result + '_';
  end;
  for Written in Result do
    HasLetter := HasLetter or (Written in ['A'..'Z', 'a'..'z']);
  if not HasLetter then
    Exit('');
  if Result[1] in ['0'..'9'] then
    Result := '_' + Result;
end;

function ImportedNames(const Names: TStringArray; const Fallback: string): TStringArray;
var
  Taken: TNameIndex;
  Index: integer;
  Wanted: string;
begin
  Result := nil;
  SetLength(Result, Length(Names));
  Taken := TNameIndex.Create;
  try
    // Each name is held by the index itself: only whether it is taken matters
    for Index := 0 to High(Names) do
      if IsValidName(Names[Index]) and (Length(Names[Index]) <= NAME_MAX_LENGTH) and (Length(Taken.Find(Names[Index])) = 0) then
      begin
        Result[Index] := Names[Index];
        Taken.Add(Names[Index], Taken);
      end;
    for Index := 0 to High(Names) do
      if Result[Index] = '' then
      begin
        Wanted := LatinName(Names[Index]);
        if Wanted = '' then
          Wanted := Fallback;
        Result[Index] := Taken.NextFree(Wanted, nil, '');
        Taken.Add(Result[Index], Taken);
      end;
  finally
    FreeAndNil(Taken);
  end;
end;

end.
