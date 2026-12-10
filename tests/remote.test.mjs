// Runs the app's real screens in a PC interpreter. It lacks some Roku node types, so this adds
// empty versions of them to a copy of the app. Nothing is drawn: only movement and state are tested.
// Timers don't fire there either, so the test calls what they would start.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { cpSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import test from 'node:test';

const root = resolve('dist/remote-test');
const stubs = {
  Animation: ['control:string', 'state:string', 'duration:float', 'easeFunction:string', 'repeat:boolean'],
  FloatFieldInterpolator: ['key:floatarray', 'keyValue:floatarray', 'fieldToInterp:string'],
  Vector2DFieldInterpolator: ['key:floatarray', 'keyValue:array', 'fieldToInterp:string'],
  Task: ['control:string', 'functionName:string'],
  Audio: ['control:string', 'state:string', 'content:node', 'loop:boolean'],
  SoundEffect: ['uri:string', 'control:string', 'state:string', 'loadStatus:string', 'volume:integer'],
  Video: ['control:string', 'state:string', 'errorCode:integer', 'position:float', 'duration:float', 'seek:float', 'content:node', 'notificationInterval:float', 'bufferingStatus:assocarray', 'width:float', 'height:float', 'mute:boolean', 'enableUI:boolean', 'enableTrickPlay:boolean', 'suppressCaptions:boolean', 'availableAudioTracks:array', 'currentAudioTrack:string', 'audioTrack:string', 'availableSubtitleTracks:array', 'currentSubtitleTrack:string', 'subtitleTrack:string', 'globalCaptionMode:string'],
  LabelList: ['itemSelected:integer', 'itemFocused:integer', 'content:node', 'jumpToItem:integer'],
};

test('remote control on the real screens', () => {
  rmSync(root, { recursive: true, force: true });
  mkdirSync(root, { recursive: true });
  for (const folder of ['source', 'components']) cpSync(folder, `${root}/${folder}`, { recursive: true });
  for (const [name, fields] of Object.entries(stubs)) {
    const xml = fields.map((field) => {
      const [id, type] = field.split(':');
      return `<field id="${id}" type="${type}" alwaysNotify="true" />`;
    });
    writeFileSync(`${root}/components/${name}.xml`,
      `<?xml version="1.0" encoding="utf-8" ?>\n<component name="${name}" extends="Group"><interface>${xml.join('')}</interface></component>`);
  }
  // The test plays the part of the background tasks, so they keep only their fields.
  for (const name of ['ScanTask', 'StateTask']) {
    const file = `${root}/components/${name}.xml`;
    writeFileSync(file, readFileSync(file, 'utf8').replace(/<script[^>]*\/>/g, ''));
  }
  const scene = `${root}/components/HomeScene.xml`;
  writeFileSync(scene, readFileSync(scene, 'utf8').replace('<interface>', '<interface><function name="onKeyEvent" /><function name="onHold" /><function name="prepareVideo" /><function name="onRest" /><function name="releaseVideos" /><function name="onIdle" />'));

  const player = `${root}/components/PlayerView.xml`;
  writeFileSync(player, readFileSync(player, 'utf8').replace('</interface>', '<function name="onKeyEvent" /><function name="jump" /><function name="onStartTimer" /><function name="onRepeat" /><function name="onHideTimer" /><function name="onPauseTimer" /><function name="onSleepWarning" /></interface>'));
  const viewer = `${root}/components/PhotoViewer.xml`;
  writeFileSync(viewer, readFileSync(viewer, 'utf8').replace('</interface>', '<function name="loadNear" /><function name="onSlide" /><function name="showWhenReady" /></interface>'));
  const code = `${root}/components/HomeScene.brs`;
  writeFileSync(code, readFileSync(code, 'utf8').replace('m.top.signalBeacon("AppLaunchComplete")', ''));

  const output = execFileSync(process.execPath,
    [resolve('node_modules/@rokucommunity/brs/bin/cli.js'), '--root', root, resolve('tests/remote.brs')],
    { encoding: 'utf8', cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  assert.ok(output.includes('FINISHED') && !output.includes('NOT OK'), output.slice(0, 4000));
});
