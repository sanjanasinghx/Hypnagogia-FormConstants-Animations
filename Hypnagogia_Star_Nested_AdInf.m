%% Hypnagogia nested star expansion (one panel)
% Red noisy background with black hollow outlined stars.
%
% Timing:
%   t = 0-5     noise only
%   t = 5-7     central star fades in
%   t = 7-9     central star holds
%   t = 9-30    bigger stars appear around it one by one, and the whole
%               nest slowly expands
%
% Saves an MP4 and a GIF to the Desktop.

clear; close all; clc;
rng(7); % reproducible

%% Settings
durSec = 30;
fps    = 20;
gifFps = 12;

N = 720;              % panel resolution (square)

t0_noiseEnd   = 5;
t1_centerFull = 7;
t2_nestedOn   = 9;

% colors
bgRed   = uint8([180 0 0]);   % red background
starCol = uint8([0 0 0]);     % black stars

% noise
noiseP = 0.10;        % speckle probability, constant over time
noiseDarken = 0.25;   % how much a speckle darkens the red (0..1)

% star shape (hollow outline)
outerR    = 1.00;
innerR    = 0.45;
holeScale = 0.63;     % smaller => thicker outline

% central star size
sCenter0 = 0.12;      % at emergence start
sCenter1 = 0.24;      % final central star size

% nested stars: a bigger one appears every nestPeriod seconds after t2_nestedOn
nestPeriod   = 2.0;   % seconds between new stars
maxNestStars = 12;    % cap to keep runtime down

nestGrowth = 1.23;    % size ratio between successive stars (>1)

% whole nest expands over time
globalExpandRate = 0.010;  % scale increase per second after t2_nestedOn
globalBreathAmp  = 0.02;   % slight breathing

% rotation
rotSpeed = 0.10;      % rad/sec

%% Output paths (Desktop)
desktop = char(java.lang.System.getProperty("user.home"));
desktop = fullfile(desktop, "Desktop");

mp4Path = fullfile(desktop, "Hypnagogia_Star_Nested_AdInf.mp4");
gifPath = fullfile(desktop, "Hypnagogia_Star_Nested_AdInf.gif");

%% Grid
lin = linspace(-1,1,N);
[X,Y] = meshgrid(lin,lin);

%% Figure
fig = figure('Color','w','Name','Hypnagogia Nested Stars','NumberTitle','off');
set(fig,'Units','pixels','Position',[80 80 1100 900],'Renderer','opengl');
ax = axes(fig); axis(ax,'off'); axis(ax,'image'); hold(ax,'on');

% initial frame
frameRGB = uint8(zeros(N,N,3));
frameRGB(:,:,1) = bgRed(1);
frameRGB(:,:,2) = bgRed(2);
frameRGB(:,:,3) = bgRed(3);

hImg = imshow(frameRGB,'Parent',ax);

% titles
mainTitle  = 'Hypnagogic nested stars: from noise to expanding geometry';
panelTitle = 'Nested star field (outlined hollow stars)';

text(ax,0.5,1.04,mainTitle,'Units','normalized',...
    'HorizontalAlignment','center','VerticalAlignment','bottom',...
    'FontWeight','bold','FontSize',18,'Color',[0 0 0]);

text(ax,0.5,1.01,panelTitle,'Units','normalized',...
    'HorizontalAlignment','center','VerticalAlignment','bottom',...
    'FontWeight','bold','FontSize',14,'Color',[0 0 0]);

tStamp = text(ax,0.02,0.03,'t = 0.0s','Units','normalized',...
    'HorizontalAlignment','left','VerticalAlignment','bottom',...
    'FontWeight','bold','FontSize',18,'Color',[1 1 1]);

drawnow;

%% Writers
nFrames   = round(durSec*fps);
gifStride = max(1, round(fps/gifFps));

% MP4, or AVI if MP4 fails
useMp4 = true;
try
    v = VideoWriter(mp4Path,'MPEG-4');
    v.FrameRate = fps;
    v.Quality   = 100;
    open(v);
catch
    useMp4 = false;
    warning('MP4 writer failed; falling back to Motion JPEG AVI.');
    mp4Path = strrep(mp4Path,'.mp4','.avi');
    v = VideoWriter(mp4Path,'Motion JPEG AVI');
    v.FrameRate = fps;
    open(v);
end

gifInitialized = false;
gifMap = [];

%% Main loop
for k = 1:nFrames
    t = (k-1)/fps;

    % red background
    frameRGB(:,:,1) = bgRed(1);
    frameRGB(:,:,2) = bgRed(2);
    frameRGB(:,:,3) = bgRed(3);

    % speckle noise
    speck = rand(N,N) < noiseP;
    for c = 1:3
        tmp = double(frameRGB(:,:,c));
        tmp(speck) = tmp(speck) * (1 - noiseDarken);
        frameRGB(:,:,c) = uint8(tmp);
    end

    starMask = false(N,N);

    % global expansion once the nested stars start
    if t < t2_nestedOn
        globalS = 1.0;
    else
        globalS = 1.0 + globalExpandRate*(t - t2_nestedOn);
    end
    globalS = globalS * (1 + globalBreathAmp*sin(2*pi*t/6));

    phi = rotSpeed * t;

    % central star (t = 5-7)
    if t >= t0_noiseEnd
        aCenter = smoothstep(t0_noiseEnd, t1_centerFull, t); % 0 to 1
        sC = lerp(sCenter0, sCenter1, aCenter);

        mC = starRingMask(X,Y,0,0,sC*globalS,phi,outerR,innerR,holeScale);

        % starts as random sparse pixels, ends solid black
        if aCenter < 0.999
            mC = mC & (rand(N,N) < aCenter);
        end
        starMask = starMask | mC;
    end

    % nested stars (t >= 9), each one bigger than the last
    if t >= t2_nestedOn
        % how many have started so far
        nNest = floor((t - t2_nestedOn)/nestPeriod) + 1;
        nNest = min(nNest, maxNestStars);

        baseSize = sCenter1;

        for iNest = 1:nNest
            tStart = t2_nestedOn + (iNest-1)*nestPeriod;

            % fade in over 2 s
            a = smoothstep(tStart, tStart+2.0, t);

            sN = baseSize * (nestGrowth^iNest);

            mN = starRingMask(X,Y,0,0,sN*globalS,phi,outerR,innerR,holeScale);

            if a < 0.999
                mN = mN & (rand(N,N) < a);
            end

            starMask = starMask | mN;
        end
    end

    for c = 1:3
        tmp = frameRGB(:,:,c);
        tmp(starMask) = starCol(c);
        frameRGB(:,:,c) = tmp;
    end

    set(hImg,'CData',frameRGB);
    set(tStamp,'String',sprintf('t = %.1fs',t));
    drawnow limitrate;

    % capture the figure (writing raw frames gave glitch stripes here)
    fr = getframe(fig);
    writeVideo(v, fr);

    % GIF uses fewer frames
    if mod(k,gifStride)==0 || k==1 || k==nFrames
        [im, cm] = rgb2ind(fr.cdata, 256);
        if ~gifInitialized
            gifMap = cm;
            imwrite(im, gifMap, gifPath, 'gif', 'LoopCount', inf, 'DelayTime', 1/gifFps);
            gifInitialized = true;
        else
            imwrite(im, gifMap, gifPath, 'gif', 'WriteMode', 'append', 'DelayTime', 1/gifFps);
        end
    end
end

close(v);

fprintf('\nDone.\nSaved video: %s\nSaved GIF:   %s\n', mp4Path, gifPath);

%% Local functions
function s = smoothstep(e0,e1,x)
    if x<=e0, s=0; return; end
    if x>=e1, s=1; return; end
    u = (x-e0)/(e1-e0);
    s = u*u*(3-2*u);
end

function y = lerp(a,b,t)
    y = a + (b-a)*t;
end

function mask = starRingMask(X,Y,cx,cy,s,phi,outerR,innerR,holeScale)
% hollow 5-point star: outer star minus a scaled-down copy
    x = (X - cx) ./ s;
    y = (Y - cy) ./ s;

    c = cos(-phi); si = sin(-phi);
    xr = c.*x - si.*y;
    yr = si.*x + c.*y;

    n = 5;
    ang0 = -pi/2; % point up
    vx = zeros(1,2*n);
    vy = zeros(1,2*n);
    for k = 1:(2*n)
        a = ang0 + (k-1)*pi/n;
        if mod(k,2)==1
            r = outerR;
        else
            r = innerR;
        end
        vx(k) = r*cos(a);
        vy(k) = r*sin(a);
    end

    outer = inpolygon(xr, yr, vx, vy);

    vx2 = vx * holeScale;
    vy2 = vy * holeScale;
    inner = inpolygon(xr, yr, vx2, vy2);

    mask = outer & ~inner;
end
