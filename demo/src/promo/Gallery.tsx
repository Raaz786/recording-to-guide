import React from "react";
import { IFrame, staticFile } from "remotion";
import { CAPTURE, Capture, Stage, Window } from "./parts";

// Gallery images, 1270 x 760 (render with --scale=2). Each is a real capture inside a drawn window frame.

export type GalleryProps = {
  headline: string;
  /** A capture name from public/captures, or "guide" for the exported HTML guide. */
  show: string;
};

export const GalleryImage: React.FC<GalleryProps> = ({ headline, show }) => (
  <Stage headline={headline} fontSize={44} top={44} gap={36}>
    {show === "guide" ? (
      <Window width={1040} title="guide.html">
        <IFrame src={staticFile("captures/guide.html")} style={{ width: CAPTURE.width, height: CAPTURE.height, border: "none", background: "#FFFFFF" }} />
      </Window>
    ) : (
      <Window width={1040} dark title="Recording to Guide">
        <Capture name={show} />
      </Window>
    )}
  </Stage>
);

export const galleryImages: Array<{ id: string } & GalleryProps> = [
  { id: "gallery-1-editor", headline: "Record it once. Hand over the guide.", show: "app-editor-1" },
  { id: "gallery-2-drop", headline: "Drop in a screen recording", show: "app-drop" },
  { id: "gallery-3-steps", headline: "Every screen change becomes a step you can edit", show: "app-editor-3" },
  { id: "gallery-4-export", headline: "Export a guide anyone can follow", show: "guide" },
];
