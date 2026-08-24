program blobs_main;

{$mode objfpc}{$H+}

uses
  raylib, raymath, math;

const
  MAX_BLOBS = 32;

type
  TBlob = record
    pos: TVector2;
    vel: TVector2;
    radius: Single;
    targetRadius: Single;
    phase: Single;
    hue: Single;
  end;

  TUniform = (
    U_TIME, U_RESOLUTION, U_BLOB_COUNT, U_BLOBS, U_PHASES,
    U_HUES, U_RADII, U_MOUSE, U_MOUSE_VEL, U_DRAG, U_MONO);

function MakeBlob(px, py, vx, vy, radius, targetRadius, phase, hue: Single): TBlob;
begin
  Result.pos.x := px;
  Result.pos.y := py;
  Result.vel.x := vx;
  Result.vel.y := vy;
  Result.radius := radius;
  Result.targetRadius := targetRadius;
  Result.phase := phase;
  Result.hue := hue;
end;

procedure BounceInBounds(var b: TBlob; width, height: Single);
var
  m: Single;
begin
  m := b.radius * 0.45;

  if b.pos.x < m then
  begin
    b.pos.x := m;
    if b.vel.x < 0.0 then b.vel.x := -b.vel.x * 0.85;
  end;
  if b.pos.x > width - m then
  begin
    b.pos.x := width - m;
    if b.vel.x > 0.0 then b.vel.x := -b.vel.x * 0.85;
  end;
  if b.pos.y < m then
  begin
    b.pos.y := m;
    if b.vel.y < 0.0 then b.vel.y := -b.vel.y * 0.85;
  end;
  if b.pos.y > height - m then
  begin
    b.pos.y := height - m;
    if b.vel.y > 0.0 then b.vel.y := -b.vel.y * 0.85;
  end;
end;

var
  blobs: array of TBlob;
  shader: TShader;
  loc: array[TUniform] of Integer;
  blobData: array[0 .. MAX_BLOBS * 2 - 1] of Single;
  phases: array[0 .. MAX_BLOBS - 1] of Single;
  hues: array[0 .. MAX_BLOBS - 1] of Single;
  radii: array[0 .. MAX_BLOBS - 1] of Single;
  resolution, mousePos, mouseVel: TVector2;
  time, nextBirthTime, prevMouseX, prevMouseY: Single;
  dragStrength, monochrome: Single;
  grabbed, screenW, screenH, i, j, count: Integer;
  dt, mx, my, mvelX, mvelY, speed, dist, s, minDist, best, d: Single;
  targetStrength, targetTwist: Single;
  n: TVector2;

begin
  SetConfigFlags(FLAG_FULLSCREEN_MODE);
  InitWindow(1920,1080, '60s - Psychedelic Blobs');
  HideCursor();
  SetTargetFPS(60);

  screenW := GetScreenWidth();
  screenH := GetScreenHeight();

  SetLength(blobs, 4);
  blobs[0] := MakeBlob(screenW * 0.225, screenH * 0.5,     0.55,  0.25, 120, 120, 0,   0);
  blobs[1] := MakeBlob(screenW * 0.525, screenH * 0.4667, -0.40,  0.30, 110, 110, 2,   100);
  blobs[2] := MakeBlob(screenW * 0.775, screenH * 0.55,    0.35, -0.25, 100, 100, 4,   210);
  blobs[3] := MakeBlob(screenW * 0.4375, screenH * 0.7833, -0.25, -0.35, 85,  85,  6,   310);

  shader := LoadShader(nil, 'blobs.fs');
  if shader.id = 0 then
  begin
    TraceLog(LOG_ERROR, 'Nie udalo sie zaladowac blobs.fs!');
    CloseWindow();
    Exit;
  end;

  loc[U_TIME]       := GetShaderLocation(shader, 'time');
  loc[U_RESOLUTION] := GetShaderLocation(shader, 'resolution');
  loc[U_BLOB_COUNT] := GetShaderLocation(shader, 'blobCount');
  loc[U_BLOBS]      := GetShaderLocation(shader, 'blobs');
  loc[U_PHASES]     := GetShaderLocation(shader, 'phases');
  loc[U_HUES]       := GetShaderLocation(shader, 'hues');
  loc[U_RADII]      := GetShaderLocation(shader, 'radii');
  loc[U_MOUSE]      := GetShaderLocation(shader, 'mouse');
  loc[U_MOUSE_VEL]  := GetShaderLocation(shader, 'mouseVel');
  loc[U_DRAG]       := GetShaderLocation(shader, 'dragStrength');
  loc[U_MONO]       := GetShaderLocation(shader, 'monochrome');

  time := 0.0;
  nextBirthTime := 4.0;
  prevMouseX := 0.0;
  prevMouseY := 0.0;
  mouseVel.x := 0.0;
  mouseVel.y := 0.0;
  dragStrength := 0.0;
  monochrome := 0.0;
  grabbed := -1;

  while not WindowShouldClose() do
  begin
    dt := Min(GetFrameTime(), 0.02);
    time := time + dt;

    screenW := GetScreenWidth();
    screenH := GetScreenHeight();

    mx := GetMouseX();
    my := GetMouseY();
    mvelX := (mx - prevMouseX) / dt;
    mvelY := (my - prevMouseY) / dt;
    prevMouseX := mx;
    prevMouseY := my;

    if IsKeyPressed(KEY_M) then
    begin
      if monochrome > 0.5 then monochrome := 0.0 else monochrome := 1.0;
    end;

    if IsMouseButtonPressed(MOUSE_BUTTON_LEFT) then
    begin
      grabbed := -1;
      best := 1e30;
      for i := 0 to High(blobs) do
      begin
        d := Sqrt(Sqr(mx - blobs[i].pos.x) + Sqr(my - blobs[i].pos.y));
        if (d < blobs[i].radius + 15.0) and (d < best) then
        begin
          best := d;
          grabbed := i;
        end;
      end;
    end;

    if (grabbed >= 0) and (grabbed < Length(blobs)) and (dt > 0.0001) then
    begin
      blobs[grabbed].vel.x := blobs[grabbed].vel.x +
        (((mx - blobs[grabbed].pos.x) / dt / 60.0 - blobs[grabbed].vel.x) * 0.3);
      blobs[grabbed].vel.y := blobs[grabbed].vel.y +
        (((my - blobs[grabbed].pos.y) / dt / 60.0 - blobs[grabbed].vel.y) * 0.3);
    end;

    if IsMouseButtonReleased(MOUSE_BUTTON_LEFT) and (grabbed >= 0) then
    begin
      blobs[grabbed].vel.x := mvelX / 60.0;
      blobs[grabbed].vel.y := mvelY / 60.0;
      grabbed := -1;
    end;

    targetStrength := 0.0;
    targetTwist := 0.0;
    if IsMouseButtonDown(MOUSE_BUTTON_LEFT) then
    begin
      speed := Sqrt(mvelX * mvelX + mvelY * mvelY);
      targetStrength := EnsureRange(speed / 350.0, 0.0, 1.4);
      targetTwist := EnsureRange(mvelX * 0.004, -1.0, 1.0);
    end;
    dragStrength := dragStrength + (targetStrength - dragStrength) * 0.25;
    mouseVel.x := mouseVel.x + (targetTwist - mouseVel.x) * 0.30;
    mouseVel.y := 0.0;

    mousePos.x := GetMouseX();
    mousePos.y := GetScreenHeight() - GetMouseY();
    resolution.x := GetScreenWidth();
    resolution.y := GetScreenHeight();

    for i := 0 to High(blobs) do
    begin
      blobs[i].vel.x := blobs[i].vel.x +
        ((Sin(time * 0.45 + blobs[i].phase) * 0.35 - blobs[i].vel.x) * 0.015);
      blobs[i].vel.y := blobs[i].vel.y +
        ((Cos(time * 0.38 + blobs[i].phase) * 0.35 - blobs[i].vel.y) * 0.015);
      blobs[i].vel.x := blobs[i].vel.x * 0.9995;
      blobs[i].vel.y := blobs[i].vel.y * 0.9995;

      blobs[i].radius := blobs[i].radius + (blobs[i].targetRadius - blobs[i].radius) * 0.02;

      speed := Vector2Length(blobs[i].vel);
      if (speed > 1.0) and (i <> grabbed) then
        blobs[i].vel := Vector2Scale(blobs[i].vel, 1.0 / speed);

      blobs[i].pos := Vector2Add(blobs[i].pos, Vector2Scale(blobs[i].vel, dt * 60.0));

      BounceInBounds(blobs[i], screenW, screenH);

      blobs[i].hue := blobs[i].hue + dt * 5.0;
      if blobs[i].hue >= 360.0 then blobs[i].hue := blobs[i].hue - 360.0;
    end;

    for i := 0 to High(blobs) - 1 do
    begin
      for j := i + 1 to High(blobs) do
      begin
        n := Vector2Subtract(blobs[j].pos, blobs[i].pos);
        dist := Vector2Length(n);
        if dist < 1.0 then Continue;
        n := Vector2Scale(n, 1.0 / dist);

        if dist < 350.0 then
        begin
          s := 0.0025 * (1.0 - dist / 350.0);
          blobs[i].vel := Vector2Add(blobs[i].vel, Vector2Scale(n, s));
          blobs[j].vel := Vector2Subtract(blobs[j].vel, Vector2Scale(n, s));
        end;

        minDist := (blobs[i].radius + blobs[j].radius) * 0.5;
        if dist < minDist then
        begin
          s := 0.005 * (1.0 - dist / minDist);
          blobs[i].vel := Vector2Subtract(blobs[i].vel, Vector2Scale(n, s));
          blobs[j].vel := Vector2Add(blobs[j].vel, Vector2Scale(n, s));
        end;

        if (dist < (blobs[i].radius + blobs[j].radius) * 0.6) and
           (time > nextBirthTime) and (Length(blobs) < MAX_BLOBS) then
        begin
          SetLength(blobs, Length(blobs) + 1);
          blobs[High(blobs)] := MakeBlob(
            (blobs[i].pos.x + blobs[j].pos.x) * 0.5,
            (blobs[i].pos.y + blobs[j].pos.y) * 0.5,
            0.0, 0.0, 8.0,
            GetRandomValue(70, 120),
            GetRandomValue(0, 628) * 0.01,
            GetRandomValue(0, 359));
          nextBirthTime := time + 2.5;
        end;
      end;
    end;

    FillChar(blobData, SizeOf(blobData), 0);
    FillChar(phases, SizeOf(phases), 0);
    FillChar(hues, SizeOf(hues), 0);
    FillChar(radii, SizeOf(radii), 0);

    count := Min(Length(blobs), MAX_BLOBS);
    for i := 0 to count - 1 do
    begin
      blobData[i * 2]     := blobs[i].pos.x;
      blobData[i * 2 + 1] := blobs[i].pos.y;
      phases[i] := blobs[i].phase;
      hues[i]   := blobs[i].hue;
      radii[i]  := blobs[i].radius;
    end;

    SetShaderValue(shader, loc[U_TIME],       @time,         SHADER_UNIFORM_FLOAT);
    SetShaderValue(shader, loc[U_RESOLUTION], @resolution,   SHADER_UNIFORM_VEC2);
    SetShaderValue(shader, loc[U_BLOB_COUNT], @count,        SHADER_UNIFORM_INT);
    SetShaderValueV(shader, loc[U_BLOBS],     @blobData[0],  SHADER_UNIFORM_VEC2,  MAX_BLOBS);
    SetShaderValueV(shader, loc[U_PHASES],    @phases[0],    SHADER_UNIFORM_FLOAT, MAX_BLOBS);
    SetShaderValueV(shader, loc[U_HUES],      @hues[0],      SHADER_UNIFORM_FLOAT, MAX_BLOBS);
    SetShaderValueV(shader, loc[U_RADII],     @radii[0],     SHADER_UNIFORM_FLOAT, MAX_BLOBS);
    SetShaderValue(shader, loc[U_MOUSE],      @mousePos,     SHADER_UNIFORM_VEC2);
    SetShaderValue(shader, loc[U_MOUSE_VEL],  @mouseVel,     SHADER_UNIFORM_VEC2);
    SetShaderValue(shader, loc[U_DRAG],       @dragStrength, SHADER_UNIFORM_FLOAT);
    SetShaderValue(shader, loc[U_MONO],       @monochrome,   SHADER_UNIFORM_FLOAT);

    BeginDrawing();
    ClearBackground(BLACK);

    BeginShaderMode(shader);
    DrawRectangle(0, 0, screenW, screenH, WHITE);
    EndShaderMode();

    DrawCircleLines(GetMouseX(), GetMouseY(), 11.0, BLACK);
    DrawCircleLines(GetMouseX(), GetMouseY(), 9.0, WHITE);
    DrawCircle(GetMouseX(), GetMouseY(), 2.5, WHITE);

    EndDrawing();
  end;

  UnloadShader(shader);
  CloseWindow();
end.
