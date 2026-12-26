import { Composition, Folder, Still } from "remotion";
import { DemoRecording, RECORDING_FPS, RECORDING_SECONDS } from "./recording/DemoRecording";
import { DemoVideo, VIDEO_FPS, VIDEO_FRAMES } from "./promo/DemoVideo";
import { GalleryImage, galleryImages } from "./promo/Gallery";

export const RemotionRoot: React.FC = () => {
  return (
    <>
      {/* The made-up screen recording that the app is run on. */}
      <Composition
        id="DemoRecording"
        component={DemoRecording}
        width={1920}
        height={1200}
        fps={RECORDING_FPS}
        durationInFrames={RECORDING_SECONDS * RECORDING_FPS}
      />
      {/* Needs public/captures: see README.md. */}
      <Composition id="DemoVideo" component={DemoVideo} width={1920} height={1080} fps={VIDEO_FPS} durationInFrames={VIDEO_FRAMES} />
      <Folder name="Gallery">
        {galleryImages.map(({ id, ...props }) => (
          <Still key={id} id={id} component={GalleryImage} width={1270} height={760} defaultProps={props} />
        ))}
      </Folder>
    </>
  );
};
