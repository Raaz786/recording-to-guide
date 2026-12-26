import React from "react";
import { AbsoluteFill, Img, staticFile } from "remotion";
import { loadFont as loadDisplay } from "@remotion/google-fonts/SpaceGrotesk";
import { loadFont as loadBody } from "@remotion/google-fonts/Inter";

// Shared pieces for the gallery images and the demo video. Colours follow branding/BRAND.md.

export const display = loadDisplay("normal", { weights: ["600"], subsets: ["latin"] }).fontFamily;
export const body = loadBody("normal", { weights: ["400", "600"], subsets: ["latin"] }).fontFamily;

export const brand = {
  ink: "#101623",
  paper: "#F6F7F9",
  record: "#F0483E",
  slate: "#5B6578",
  line: "#DDE1E8",
};

/** The size the app and the exported guide were captured at, in points. */
export const CAPTURE = { width: 1270, height: 760 };

export const Mark: React.FC<{ size: number }> = ({ size }) => (
  <Img src={staticFile("mark.svg")} style={{ width: size, height: size, display: "block" }} />
);

/** A plain window frame around a real capture. `dark` matches the app; light matches a browser. */
export const Window: React.FC<{ width: number; dark?: boolean; title?: string; children: React.ReactNode }> = ({ width, dark, title, children }) => {
  const scale = width / CAPTURE.width;
  const bar = 44;
  return (
    <div
      style={{
        width,
        borderRadius: 16,
        overflow: "hidden",
        boxShadow: "0 40px 90px rgba(16, 22, 35, 0.28), 0 0 0 1px rgba(16, 22, 35, 0.12)",
        background: dark ? "#323232" : "#FFFFFF",
      }}
    >
      <div
        style={{
          height: bar,
          background: dark ? "#3A3A3C" : "#E9ECF0",
          display: "flex",
          alignItems: "center",
          padding: "0 18px",
          gap: 9,
          position: "relative",
        }}
      >
        {["#FF5F57", "#FEBC2E", "#28C840"].map((color) => (
          <div key={color} style={{ width: 13, height: 13, borderRadius: 7, background: color }} />
        ))}
        {title ? (
          <div style={{ position: "absolute", left: 0, right: 0, textAlign: "center", fontFamily: body, fontSize: 15, fontWeight: 600, color: dark ? "#D8D8DA" : "#5B6578" }}>
            {title}
          </div>
        ) : null}
      </div>
      <div style={{ width, height: CAPTURE.height * scale, position: "relative", overflow: "hidden" }}>
        <div style={{ width: CAPTURE.width, height: CAPTURE.height, scale: String(scale), transformOrigin: "top left", position: "relative" }}>{children}</div>
      </div>
    </div>
  );
};

/** A capture of the app, filling the window. */
export const Capture: React.FC<{ name: string; style?: React.CSSProperties }> = ({ name, style }) => (
  <Img src={staticFile(`captures/${name}.png`)} style={{ position: "absolute", inset: 0, width: CAPTURE.width, height: CAPTURE.height, ...style }} />
);

/** A headline over a window, on the brand's paper ground. */
export const Stage: React.FC<{ headline: string; fontSize: number; top: number; gap: number; children: React.ReactNode }> = ({ headline, fontSize, top, gap, children }) => (
  <AbsoluteFill style={{ background: brand.paper, alignItems: "center", paddingTop: top, gap }}>
    <div style={{ fontFamily: display, fontWeight: 600, fontSize, letterSpacing: "-0.02em", color: brand.ink, textAlign: "center", lineHeight: 1.1 }}>{headline}</div>
    {children}
  </AbsoluteFill>
);
