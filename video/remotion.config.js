import {Config} from "@remotion/cli/config";

// Uses the installed Chrome, so Remotion does not download its own.
Config.setBrowserExecutable("C:/Program Files/Google/Chrome/Application/chrome.exe");
Config.setChromeMode("chrome-for-testing");
Config.setChromiumOpenGlRenderer("angle");
Config.setEntryPoint("src/index.jsx");
Config.setColorSpace("bt709");
Config.setCrf(25);
Config.setAudioBitrate("128k");
Config.setX264Preset("slow");
