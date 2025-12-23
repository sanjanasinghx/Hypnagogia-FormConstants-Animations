%% Hypnagogia_Starburst_Expansion.m
% One-panel star-field expansion (black stars on red)
% Timing:
%  t = 1-7   noise only
%  t = 7-10  central star appears and grows
%  t = 11-30 more stars appear and move outward
%
% Saves a GIF and an MP4. Frames are written from RGB arrays since getframe
% gave glitches.

clear; close all; clc;
rng(7); % reproducible

%% Settings
durSec   = 30;     % total duration (sec)
fps      = 20;     % MP4 framerate
gifFps   = 12;     % GIF framerate
N        = 720;    % square resolution of the rendered panel (pixels)

outDir = fullfile(getenv("HOME"), "Desktop");
gifPath = fullfile(outDir, "Hypnagogia_Starburst_Expansion.gif");
mp4Path = fullfile(outDir, "Hypnagogia_Starburst_Expansion.mp4");

% colors (RGB uint8)
RED_BG  = uint8([150  0   0]);   % deep red
BLACK   = uint8([0 0 0]);
WHITE   = uint8([255 255 255]); % for title text

% noise strength, decays over time
noiseA0 = 0.35;     % early noise alpha (0..1)
noiseA1 = 0.10;     % late noise alpha (0..1)

% timing
tNoiseEnd   = 7;    % noise-only ends
tCenterOn0  = 7;    % central star visibility ramp start
tCenterOn1  = 10;   % central star visibility ramp end
tFieldOn0   = 11;   % surrounding stars ramp start
tFieldOn1   = 18;   % surrounding stars ramp end

% expansion
tExpand0 = 7;        % expansion starts
tExpand1 = 30;       % and runs to the end
expandMax = 2.3;     % total zoom-out by the end

% slow rotation
omegaCenter = 0.30;  % rad/sec (central)
omegaField  = 0.18;  % rad/sec (field)

% Stars
K = 28;              % number of surrounding stars
baseRmin = 0.10;     % initial radius (normalized)
baseRmax = 0.45;
starOuter0 = 0.09;   % base outer size (normalized)
starInnerFrac = 0.45; % inner radius fraction for star points
thickEdge = 0.0;     % 0 = solid fill, >0 blurs into outlines

%% Coordinate grid
x = linspace(-1, 1, N);
y = linspace(-1, 1, N);
[X,Y] = meshgrid(x,y);

R  = sqrt(X.^2 + Y.^2) + 1e-9;
TH = atan2(Y,X);

%% Star-field parameters
angles0 = 2*pi*rand(K,1);
r0      = baseRmin + (baseRmax-baseRmin)*rand(K,1);

% each star appears at a random time within the field ramp
tAppear = tFieldOn0 + (tFieldOn1 - tFieldOn0) * rand(K,1);

% phase offsets for some variation
phase = 2*pi*rand(K,1);

%% Video writers
nFrames = durSec * fps;
gifStride = max(1, round(fps / gifFps));

% raw uint8 frames, getframe gave diagonal corruption
useMp4 = true;
try
    v = VideoWriter(mp4Path, "MPEG-4");
    v.FrameRate = fps;
    v.Quality   = 95;
    open(v);
catch
    % fall back to AVI if MPEG-4 fails
    useMp4 = false;
    warning("MPEG-4 VideoWriter failed. Falling back to Motion JPEG AVI.");
    mp4Path = fullfile(outDir, "Hypnagogia_Starburst_Expansion.avi");
    v = VideoWriter(mp4Path, "Motion JPEG AVI");
    v.FrameRate = fps;
    v.Quality   = 95;
    open(v);
end

%% Main loop
gifFirst = true;

for kf = 1:nFrames
    t = (kf-1)/fps;

    % visibility ramps
    vCenter = smoothstep(tCenterOn0, tCenterOn1, t);
    vField  = smoothstep(tFieldOn0,  tFieldOn1,  t);

    noiseA = lerp(noiseA0, noiseA1, clamp01(t/durSec));

    % expansion factor, 1 up to expandMax
    e = 1 + (expandMax-1) * smoothstep(tExpand0, tExpand1, t);

    % shrinking the coordinates makes everything look like it expands
    Xz = X / e;
    Yz = Y / e;

    rotC = omegaCenter * t;
    rotF = omegaField  * t;

    % central star (Star of David) at the origin, with a slight pulse
    starSizeC = starOuter0 * (0.9 + 0.15*sin(2*pi*(t/4)));
    maskCenter = vCenter * starOfDavidMask(Xz, Yz, 0, 0, starSizeC, rotC);

    % field stars start near the center and drift out as e grows
    maskField = zeros(N,N, "double");

    for i = 1:K
        vi = vField * smoothstep(tAppear(i), tAppear(i)+2.0, t);

        if vi <= 0, continue; end

        ri = r0(i) * (0.55 + 0.65*(e-1)/(expandMax-1));
        ang = angles0(i) + 0.35*sin(0.4*t + phase(i)) + rotF;

        cx = ri * cos(ang);
        cy = ri * sin(ang);

        % size grows a bit too
        szi = starOuter0 * (0.65 + 0.60*(e-1)/(expandMax-1)) * (0.9 + 0.10*sin(0.8*t+phase(i)));

        maskField = max(maskField, vi * starOfDavidMask(Xz, Yz, cx, cy, szi, ang));
    end

    % black speckle noise, stronger early
    speck = rand(N,N) < (0.22 * noiseA + 0.04); % probability
    speck = double(speck) .* (0.55*noiseA);     % alpha-like intensity

    % total black alpha: noise + stars
    alpha = clamp01( speck + maskCenter + maskField );

    if thickEdge > 0
        alpha = clamp01(imgaussfilt(alpha, thickEdge));
    end

    % render
    frame = zeros(N,N,3, "uint8");

    frame(:,:,1) = RED_BG(1);
    frame(:,:,2) = RED_BG(2);
    frame(:,:,3) = RED_BG(3);

    % blend toward black: (1-alpha)*RED
    for c = 1:3
        frame(:,:,c) = uint8( (1-alpha) .* double(frame(:,:,c)) );
    end

    % titles, drawn into the pixels
    mainTitle  = "HYPNAGOGIC FORM CONSTANT: STAR-FIELD EXPANSION (KLUVER)";
    subTitle   = "NOISE (1-7s) -> CENTRAL STAR (7-10s) -> MULTI-STAR EXPANSION (11-30s)";
    timeLabel  = sprintf("t = %.1fs", t);

    frame = drawText5x7(frame, 22, 18,  mainTitle, WHITE, 2);
    frame = drawText5x7(frame, 22, 52,  subTitle,  WHITE, 1);

    % time stamp
    frame = drawText5x7(frame, 22, N-38, timeLabel, uint8([255 230 230]), 2);

    writeVideo(v, frame);

    % GIF uses fewer frames
    if mod(kf-1, gifStride) == 0
        [A,map] = rgb2ind(frame, 256);
        if gifFirst
            imwrite(A, map, gifPath, "gif", "LoopCount", inf, "DelayTime", 1/gifFps);
            gifFirst = false;
        else
            imwrite(A, map, gifPath, "gif", "WriteMode", "append", "DelayTime", 1/gifFps);
        end
    end
end

close(v);

fprintf("\nSaved GIF: %s\n", gifPath);
fprintf("Saved video: %s\n\n", mp4Path);

%% Helper functions

function y = clamp01(x)
y = max(0, min(1, x));
end

function y = lerp(a,b,t)
y = a + (b-a)*t;
end

function s = smoothstep(edge0, edge1, x)
% smooth 0 to 1 ramp between edge0 and edge1
if x <= edge0, s = 0; return; end
if x >= edge1, s = 1; return; end
u = (x-edge0)/(edge1-edge0);
s = u*u*(3-2*u);
end

function m = starOfDavidMask(X, Y, cx, cy, outerR, rot)
% filled Star of David (two triangles), returned as a double mask
Xp = X - cx;
Yp = Y - cy;

% rotate coordinates by -rot
cr = cos(-rot); sr = sin(-rot);
Xr = cr*Xp - sr*Yp;
Yr = sr*Xp + cr*Yp;

% triangle pointing up
ang1 = deg2rad([90 210 330]);
tx1 = outerR * cos(ang1);
ty1 = outerR * sin(ang1);

% triangle pointing down
ang2 = deg2rad([270 30 150]);
tx2 = outerR * cos(ang2);
ty2 = outerR * sin(ang2);

in1 = inpolygon(Xr, Yr, tx1, ty1);
in2 = inpolygon(Xr, Yr, tx2, ty2);

m = double(in1 | in2);
end

function img = drawText5x7(img, x0, y0, str, color, scale)
% draw text with a 5x7 pixel font into an RGB uint8 image
% x0,y0 = top-left pixel, color = uint8 [r g b], scale = integer >= 1

str = upper(char(str));

font = font5x7();

x = x0; y = y0;
H = size(img,1); W = size(img,2);

for k = 1:length(str)
    ch = str(k);
    if ch == newline
        y = y + 10*scale;
        x = x0;
        continue;
    end
    if ~isKey(font, ch)
        glyph = zeros(7,5);
    else
        glyph = font(ch);
    end

    % scaled glyph
    glyphS = kron(glyph, ones(scale));
    gh = size(glyphS,1); gw = size(glyphS,2);

    % bounds
    x1 = x; x2 = min(W, x+gw-1);
    y1 = y; y2 = min(H, y+gh-1);

    if x1 <= W && y1 <= H
        gCrop = glyphS(1:(y2-y1+1), 1:(x2-x1+1)) > 0;
        for c = 1:3
            patch = img(y1:y2, x1:x2, c);
            patch(gCrop) = color(c);
            img(y1:y2, x1:x2, c) = patch;
        end
    end

    x = x + (gw + 2*scale); % next character
end
end

function F = font5x7()
% 5x7 font for the characters used here, each glyph is 7x5 (1 = ink)
F = containers.Map('KeyType','char','ValueType','any');

F(' ') = zeros(7,5);
F('-') = [zeros(3,5); ones(1,5); zeros(3,5)];
F('>') = [1 0 0 0 0; 0 1 0 0 0; 0 0 1 0 0; 0 0 0 1 0; 0 0 1 0 0; 0 1 0 0 0; 1 0 0 0 0];
F('=') = [zeros(2,5); ones(1,5); zeros(1,5); ones(1,5); zeros(2,5)];
F(':') = [0 0 0 0 0; 0 1 1 0 0; 0 1 1 0 0; 0 0 0 0 0; 0 1 1 0 0; 0 1 1 0 0; 0 0 0 0 0];
F('(') = [0 0 1 0 0; 0 1 0 0 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0; 0 1 0 0 0; 0 0 1 0 0];
F(')') = [0 1 0 0 0; 0 0 1 0 0; 0 0 0 1 0; 0 0 0 1 0; 0 0 0 1 0; 0 0 1 0 0; 0 1 0 0 0];
F('/') = [0 0 0 0 1; 0 0 0 1 0; 0 0 1 0 0; 0 1 0 0 0; 1 0 0 0 0; 0 0 0 0 0; 0 0 0 0 0];
F('.') = [zeros(6,5); 0 1 1 0 0];

% digits
F('0') = [0 1 1 1 0; 1 0 0 0 1; 1 0 1 0 1; 1 0 1 0 1; 1 0 1 0 1; 1 0 0 0 1; 0 1 1 1 0];
F('1') = [0 0 1 0 0; 0 1 1 0 0; 1 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 1 1 1 1 1];
F('2') = [0 1 1 1 0; 1 0 0 0 1; 0 0 0 0 1; 0 0 0 1 0; 0 0 1 0 0; 0 1 0 0 0; 1 1 1 1 1];
F('3') = [1 1 1 1 0; 0 0 0 0 1; 0 0 1 1 0; 0 0 0 0 1; 0 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0];
F('4') = [0 0 0 1 0; 0 0 1 1 0; 0 1 0 1 0; 1 0 0 1 0; 1 1 1 1 1; 0 0 0 1 0; 0 0 0 1 0];
F('5') = [1 1 1 1 1; 1 0 0 0 0; 1 1 1 1 0; 0 0 0 0 1; 0 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0];
F('6') = [0 0 1 1 0; 0 1 0 0 0; 1 0 0 0 0; 1 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0];
F('7') = [1 1 1 1 1; 0 0 0 0 1; 0 0 0 1 0; 0 0 1 0 0; 0 1 0 0 0; 0 1 0 0 0; 0 1 0 0 0];
F('8') = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0];
F('9') = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 1; 0 0 0 0 1; 0 0 0 1 0; 0 1 1 0 0];

% letters used in the titles
F('A') = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 1 1 1 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1];
F('B') = [1 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 1 1 1 0];
F('C') = [0 1 1 1 1; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0; 0 1 1 1 1];
F('D') = [1 1 1 0 0; 1 0 0 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 1 0; 1 1 1 0 0];
F('E') = [1 1 1 1 1; 1 0 0 0 0; 1 0 0 0 0; 1 1 1 1 0; 1 0 0 0 0; 1 0 0 0 0; 1 1 1 1 1];
F('F') = [1 1 1 1 1; 1 0 0 0 0; 1 0 0 0 0; 1 1 1 1 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0];
F('G') = [0 1 1 1 1; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 1 1; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 1];
F('H') = [1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 1 1 1 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1];
F('I') = [1 1 1 1 1; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 1 1 1 1 1];
F('K') = [1 0 0 0 1; 1 0 0 1 0; 1 0 1 0 0; 1 1 0 0 0; 1 0 1 0 0; 1 0 0 1 0; 1 0 0 0 1];
F('L') = [1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0; 1 1 1 1 1];
F('M') = [1 0 0 0 1; 1 1 0 1 1; 1 0 1 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1];
F('N') = [1 0 0 0 1; 1 1 0 0 1; 1 0 1 0 1; 1 0 0 1 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1];
F('O') = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0];
F('P') = [1 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 1 1 1 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0];
F('R') = [1 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 1 1 1 0; 1 0 1 0 0; 1 0 0 1 0; 1 0 0 0 1];
F('S') = [0 1 1 1 1; 1 0 0 0 0; 1 0 0 0 0; 0 1 1 1 0; 0 0 0 0 1; 0 0 0 0 1; 1 1 1 1 0];
F('T') = [1 1 1 1 1; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0];
F('U') = [1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0];
F('X') = [1 0 0 0 1; 0 1 0 1 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 0 1 0 1 0; 1 0 0 0 1];
F('Y') = [1 0 0 0 1; 0 1 0 1 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0; 0 0 1 0 0];
end
