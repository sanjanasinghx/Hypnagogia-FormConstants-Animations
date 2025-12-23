%% Hypnagogia: red swirls and radial tunnel, neon red on black (MP4 + GIF)
% Two panels side by side: tunnel swirl (left), vortex spiral (right).
% Frames are written straight from RGB arrays, no getframe.

clear; close all; clc;

%% Output
outBase = 'Hypnagogia_RedSwirls_Tunnel';
mp4File = [outBase '.mp4'];
gifFile = [outBase '.gif'];

fps       = 24;
numFrames = 240;      % ~10 seconds
gifDelay  = 1/fps;

%% Canvas
N = 520;              % size per panel
W = 2*N;

x = linspace(-1,1,N);
y = linspace(-1,1,N);
[X,Y] = meshgrid(x,y);

R = sqrt(X.^2 + Y.^2) + 1e-9;
Th = atan2(Y,X);
Th = mod(Th, 2*pi);

% vignette: dark edges, bright center
vignette = exp(-(R/0.97).^6);

%% Neon look
% glow blur (no toolboxes needed)
glowSigma = 2.2;     % increase = softer glow
glowMix   = 0.55;    % glow strength
gammaVal  = 0.75;    % <1 brightens mid-tones

% band sharpness, higher = thinner rings
sharpness = 6.0;

%% Pattern parameters
% left: tunnel swirl
ringFreq   = 14.0;    % number of rings
twistGain  = 3.2;     % how much swirl twists with radius
rotSpeed   = 0.9;     % angular rotation speed
breatheAmp = 0.085;   % radial breathing amplitude (ascend/descend)

% right: vortex spiral
spiralArms   = 6.0;
spiralTight  = 10.5;  % higher = tighter spiral
vortexWobble = 0.22;  % subtle warping
vortexSpeed  = 0.7;

%% GIF colormap
% fixed black-to-red palette so colors don't jump between frames
cmap = [linspace(0,1,256)' zeros(256,1) zeros(256,1)];

%% Video writer
v = VideoWriter(mp4File,'MPEG-4');
v.FrameRate = fps;
open(v);

%% Main loop
for k = 1:numFrames
    t = (k-1)/fps;

    breathe = breatheAmp * sin(2*pi*0.12*t);   % slow expand/contract

    % left panel: rings + twist that grows with radius + rotation
    phaseL = 2*pi*( ringFreq*(R + breathe) ...
                  + (twistGain/(2*pi)) * Th .* (1.2 + 0.8*R) ...
                  - rotSpeed*t );

    baseL = 0.5 + 0.5*sin(phaseL);

    % sigmoid turns the sine into sharp bands
    bandsL = 1 ./ (1 + exp(-sharpness*(baseL - 0.55)));

    % break the rings into arcs
    arcGate = 0.55 + 0.45*sin( 9*Th + 2.2*sin(2*pi*0.08*t) + 2.0*R );
    arcGate = 1 ./ (1 + exp(-10*(arcGate - 0.35)));

    leftI = (bandsL .* arcGate) .* vignette;

    % right panel: log spiral, arms*theta + tight*log(r) + rotation + wobble
    Th2 = Th + 0.35*sin(2*pi*0.10*t) + vortexWobble*sin(3*Th - 2*pi*0.06*t).*R;
    phaseR = spiralArms*Th2 + spiralTight*log(R + 1e-4) - 2*pi*vortexSpeed*t;

    baseR = 0.5 + 0.5*sin(phaseR);
    bandsR = 1 ./ (1 + exp(-sharpness*(baseR - 0.55)));

    % radial pulses for the tunnel effect
    radialPulse = 0.5 + 0.5*sin(2*pi*(10*(R + 0.8*breathe) - 0.35*t));
    radialPulse = 1 ./ (1 + exp(-5*(radialPulse - 0.5)));

    rightI = (bandsR .* (0.55 + 0.45*radialPulse)) .* vignette;

    % gamma + glow
    leftI  = leftI.^gammaVal;
    rightI = rightI.^gammaVal;

    leftGlow  = gaussianBlur2D(leftI, glowSigma);
    rightGlow = gaussianBlur2D(rightI, glowSigma);

    leftI  = (1-glowMix)*leftI  + glowMix*leftGlow;
    rightI = (1-glowMix)*rightI + glowMix*rightGlow;

    leftI  = min(max(leftI,0),1);
    rightI = min(max(rightI,0),1);

    % red channel only
    leftRGB  = zeros(N,N,3,'uint8');
    rightRGB = zeros(N,N,3,'uint8');

    leftRGB(:,:,1)  = uint8(255 * leftI);
    rightRGB(:,:,1) = uint8(255 * rightI);

    frameRGB = [leftRGB, rightRGB];  % N x (2N) x 3

    writeVideo(v, frameRGB);

    A = rgb2ind(im2double(frameRGB), cmap, 'nodither');
    if k == 1
        imwrite(A, cmap, gifFile, 'gif', 'LoopCount', inf, 'DelayTime', gifDelay);
    else
        imwrite(A, cmap, gifFile, 'gif', 'WriteMode', 'append', 'DelayTime', gifDelay);
    end

    if mod(k, 40) == 0
        fprintf('Frame %d / %d\n', k, numFrames);
    end
end

close(v);
fprintf('\nSaved MP4: %s\nSaved GIF: %s\n', mp4File, gifFile);

%% Gaussian blur (no toolboxes)
function out = gaussianBlur2D(img, sigma)
    if sigma <= 0
        out = img;
        return;
    end
    rad = max(1, ceil(3*sigma));
    ax = -rad:rad;
    g1 = exp(-(ax.^2)/(2*sigma^2));
    g1 = g1 / sum(g1);
    % separable blur: x then y
    out = conv2(img, g1, 'same');
    out = conv2(out, g1', 'same');
end
