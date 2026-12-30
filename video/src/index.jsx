import {Composition, registerRoot, staticFile} from "remotion";
import {Scene} from "./Scene.jsx";

const KEYS = ["sekolah_3", "sekolah_6", "jalan_3", "jalan_6", "hobi_3", "alam_3", "sifat_3", "sifat_6", "umum_3", "umum_6"];

const load = async ({props}) => {
  const timing = await (await fetch(staticFile(`${props.scene}/timing.json`))).json();
  return {durationInFrames: timing.frames, fps: timing.fps, props: {...props, timing}};
};

registerRoot(() =>
  KEYS.map((scene) => (
    <Composition
      key={scene}
      id={scene.replace("_", "-")}
      component={Scene}
      width={1280}
      height={720}
      fps={24}
      durationInFrames={24}
      defaultProps={{scene, timing: null}}
      calculateMetadata={load}
    />
  )),
);
