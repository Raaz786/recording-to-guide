import React from "react";
import { AbsoluteFill, Easing, Sequence, interpolate, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { Audio } from "@remotion/media";
import { loadFont } from "@remotion/google-fonts/Inter";
import { ClientsScreen, NewReportScreen, OverviewScreen, PreviewScreen, ReportsScreen, SentScreen } from "./Screens";

const { fontFamily } = loadFont("normal", { weights: ["400", "600"], subsets: ["latin"] });

// A made-up screen recording: someone sends a client their monthly report in a fictional tool.
// Screens cut instantly, as a real app does, and a narrator says what to do on each one.

export const RECORDING_FPS = 30;

/** Each screen, when it appears (seconds), and when its narration starts. */
const screens = [
  { at: 0, say: 0.6, Screen: ClientsScreen },
  { at: 5, say: 5.6, Screen: OverviewScreen },
  { at: 10, say: 10.6, Screen: ReportsScreen },
  { at: 15, say: 15.6, Screen: NewReportScreen },
  { at: 21, say: 21.6, Screen: PreviewScreen },
  { at: 26, say: 26.6, Screen: SentScreen },
];

export const RECORDING_SECONDS = 30;

/** Where the pointer is at each moment (seconds), and when it clicks. */
const path = [
  { t: 0, x: 1380, y: 940 },
  { t: 3.2, x: 1380, y: 940 },
  { t: 4.4, x: 560, y: 291 },
  { t: 8.2, x: 560, y: 291 },
  { t: 9.4, x: 600, y: 228 },
  { t: 13.2, x: 600, y: 228 },
  { t: 14.4, x: 1746, y: 141 },
  { t: 19.0, x: 1746, y: 141 },
  { t: 20.2, x: 1398, y: 747 },
  { t: 23.8, x: 1398, y: 747 },
  { t: 25.0, x: 1731, y: 141 },
  { t: 30, x: 1731, y: 141 },
];
const clicks = [4.6, 9.6, 14.6, 20.6, 25.6];

const Pointer: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const times = path.map((point) => point.t * fps);
  const options = { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: Easing.bezier(0.4, 0, 0.2, 1) } as const;
  const x = interpolate(frame, times, path.map((point) => point.x), options);
  const y = interpolate(frame, times, path.map((point) => point.y), options);

  return (
    <AbsoluteFill>
      {clicks.map((click) => {
        const progress = interpolate(frame, [click * fps, (click + 0.35) * fps], [0, 1], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
        if (progress <= 0 || progress >= 1) return null;
        const size = 30 + progress * 60;
        return (
          <div
            key={click}
            style={{ position: "absolute", left: x - size / 2, top: y - size / 2, width: size, height: size, borderRadius: size, border: "4px solid #0F766E", opacity: 1 - progress }}
          />
        );
      })}
      <svg width={36} height={52} viewBox="0 0 18 26" style={{ position: "absolute", left: x, top: y }}>
        <path d="M1 1 L1 20 L6 15.5 L9.5 24 L12.5 22.7 L9 14.5 L16 14.5 Z" fill="#111111" stroke="#FFFFFF" strokeWidth={1.4} strokeLinejoin="round" />
      </svg>
    </AbsoluteFill>
  );
};

export const DemoRecording: React.FC = () => {
  const { fps } = useVideoConfig();
  return (
    <AbsoluteFill style={{ fontFamily }}>
      {screens.map(({ at, Screen }, index) => {
        const end = index + 1 < screens.length ? screens[index + 1].at : RECORDING_SECONDS;
        return (
          <Sequence key={at} name={`Screen ${index + 1}`} from={at * fps} durationInFrames={(end - at) * fps}>
            <Screen />
          </Sequence>
        );
      })}
      {screens.map(({ say }, index) => (
        <Audio key={say} name={`Narration ${index + 1}`} src={staticFile(`narration/step-${index + 1}.wav`)} from={Math.round(say * fps)} />
      ))}
      <Pointer />
    </AbsoluteFill>
  );
};
