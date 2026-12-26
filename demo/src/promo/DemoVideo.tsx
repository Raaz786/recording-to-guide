import React from "react";
import { AbsoluteFill, Easing, IFrame, interpolate, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { Video } from "@remotion/media";
import { TransitionSeries, linearTiming } from "@remotion/transitions";
import { fade } from "@remotion/transitions/fade";
import { CAPTURE, Capture, Mark, Stage, Window, body, brand, display } from "./parts";

// The demo video: 1920 x 1080, silent, with on-screen captions.
// The recording, the app screens and the exported guide are all real captures.

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
const ease = Easing.bezier(0.16, 1, 0.3, 1);
const WINDOW = 1320;

const Intro: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  return (
    <AbsoluteFill style={{ background: brand.ink, alignItems: "center", justifyContent: "center", gap: 56 }}>
      <div style={{ scale: interpolate(frame, [0, 0.8 * fps], [0.7, 1], { ...clamp, easing: ease }), opacity: interpolate(frame, [0, 0.5 * fps], [0, 1], clamp) }}>
        <Mark size={220} />
      </div>
      <div
        style={{
          fontFamily: display,
          fontWeight: 600,
          fontSize: 112,
          lineHeight: 1.05,
          letterSpacing: "-0.02em",
          color: brand.paper,
          textAlign: "center",
          opacity: interpolate(frame, [0.5 * fps, 1.2 * fps], [0, 1], clamp),
          translate: interpolate(frame, [0.5 * fps, 1.2 * fps], ["0px 24px", "0px 0px"], { ...clamp, easing: ease }),
        }}
      >
        Record it once.
        <br />
        Hand over the guide.
      </div>
    </AbsoluteFill>
  );
};

const RecordingScene: React.FC = () => (
  <Stage headline="Start with a screen recording you already made" fontSize={60} top={64} gap={44}>
    <Window width={WINDOW} title="Screen Recording.mov">
      {/* 1920 x 1200 recording, shown at three times its speed. */}
      <Video src={staticFile("captures/demo-recording.mp4")} muted playbackRate={3} style={{ width: CAPTURE.width, height: (CAPTURE.width * 1200) / 1920 }} />
    </Window>
  </Stage>
);

const DropScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  return (
    <Stage headline="Drop it on Recording to Guide" fontSize={60} top={64} gap={44}>
      <Window width={WINDOW} dark title="Recording to Guide">
        <Capture name="app-drop" />
        {/* A stand-in for the file being dragged in. */}
        <div
          style={{
            position: "absolute",
            left: 0,
            top: 0,
            translate: interpolate(frame, [0.4 * fps, 2 * fps], ["90px 600px", "505px 300px"], { ...clamp, easing: ease }),
            opacity: interpolate(frame, [0.4 * fps, 0.8 * fps, 2.4 * fps, 3 * fps], [0, 1, 1, 0], clamp),
            background: brand.paper,
            color: brand.ink,
            borderRadius: 12,
            padding: "14px 20px",
            display: "flex",
            alignItems: "center",
            gap: 12,
            fontFamily: body,
            fontWeight: 600,
            fontSize: 20,
            boxShadow: "0 16px 40px rgba(0,0,0,0.45)",
          }}
        >
          <div style={{ width: 14, height: 14, borderRadius: 7, background: brand.record }} />
          Screen Recording.mov
        </div>
      </Window>
    </Stage>
  );
};

const StepsScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  return (
    <Stage headline="Every screen change becomes a step. Your words become the text." fontSize={54} top={68} gap={44}>
      <Window width={WINDOW} dark title="Recording to Guide">
        <Capture name="app-editor-1" />
        <Capture name="app-editor-3" style={{ opacity: interpolate(frame, [3 * fps, 3.6 * fps], [0, 1], clamp) }} />
        <Capture name="app-editor-5" style={{ opacity: interpolate(frame, [6 * fps, 6.6 * fps], [0, 1], clamp) }} />
      </Window>
    </Stage>
  );
};

const ExportScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  return (
    <Stage headline="Export a guide anyone can follow" fontSize={60} top={64} gap={44}>
      <Window width={WINDOW} title="guide.html">
        <div style={{ translate: interpolate(frame, [1 * fps, 5.5 * fps], ["0px 0px", "0px -1500px"], { ...clamp, easing: Easing.bezier(0.45, 0, 0.55, 1) }) }}>
          <IFrame src={staticFile("captures/guide.html")} style={{ width: CAPTURE.width, height: 2600, border: "none", background: "#FFFFFF" }} />
        </div>
      </Window>
    </Stage>
  );
};

const Outro: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  return (
    <AbsoluteFill style={{ background: brand.ink, alignItems: "center", justifyContent: "center", gap: 40, opacity: interpolate(frame, [0, 0.5 * fps], [0, 1], clamp) }}>
      <Mark size={160} />
      <div style={{ fontFamily: display, fontWeight: 600, fontSize: 84, letterSpacing: "-0.02em", color: brand.paper, textAlign: "center", lineHeight: 1.1 }}>
        Free and open source.
        <br />
        Runs entirely on your Mac.
      </div>
      <div style={{ fontFamily: body, fontSize: 40, color: "#C3C9D6" }}>github.com/Raaz786/recording-to-guide</div>
    </AbsoluteFill>
  );
};

const scenes: Array<{ name: string; seconds: number; Scene: React.FC }> = [
  { name: "Intro", seconds: 3.5, Scene: Intro },
  { name: "Recording", seconds: 8, Scene: RecordingScene },
  { name: "Drop", seconds: 4, Scene: DropScene },
  { name: "Steps", seconds: 9.5, Scene: StepsScene },
  { name: "Export", seconds: 6.5, Scene: ExportScene },
  { name: "Outro", seconds: 4.5, Scene: Outro },
];

export const VIDEO_FPS = 30;
const FADE = 12;
export const VIDEO_FRAMES = scenes.reduce((total, scene) => total + scene.seconds * VIDEO_FPS, 0) - FADE * (scenes.length - 1);

export const DemoVideo: React.FC = () => (
  <TransitionSeries>
    {scenes.map(({ name, seconds, Scene }, index) => (
      <React.Fragment key={name}>
        {index > 0 ? <TransitionSeries.Transition presentation={fade()} timing={linearTiming({ durationInFrames: FADE })} /> : null}
        <TransitionSeries.Sequence name={name} durationInFrames={seconds * VIDEO_FPS}>
          <Scene />
        </TransitionSeries.Sequence>
      </React.Fragment>
    ))}
  </TransitionSeries>
);
