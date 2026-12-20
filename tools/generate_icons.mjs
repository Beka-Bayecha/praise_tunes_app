import sharp from 'sharp';
import { readFileSync, mkdirSync, existsSync } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const root = join(__dirname, '..');
const svgPath = join(root, 'assets', 'images', 'melos_icon.svg');
const svgBuffer = readFileSync(svgPath);

function ensureDir(dir) {
  if (!existsSync(dir)) mkdirSync(dir, { recursive: true });
}

async function png(size, outPath) {
  ensureDir(dirname(outPath));
  await sharp(svgBuffer)
    .resize(size, size)
    .png()
    .toFile(outPath);
  console.log(`  ${size}x${size} -> ${outPath.replace(root, '')}`);
}

// ── Flutter asset icon (used by flutter_launcher_icons) ───────────────────
await png(1024, join(root, 'assets', 'images', 'melos_app_icon.png'));

// ── Android mipmap launcher icons ─────────────────────────────────────────
const androidRes = join(root, 'android', 'app', 'src', 'main', 'res');
await png(48,  join(androidRes, 'mipmap-mdpi',    'ic_launcher.png'));
await png(72,  join(androidRes, 'mipmap-hdpi',    'ic_launcher.png'));
await png(96,  join(androidRes, 'mipmap-xhdpi',   'ic_launcher.png'));
await png(144, join(androidRes, 'mipmap-xxhdpi',  'ic_launcher.png'));
await png(192, join(androidRes, 'mipmap-xxxhdpi', 'ic_launcher.png'));

// ── Android adaptive icon foreground (the design on transparent bg — just the icon without bg)
// For adaptive we use the full icon as foreground since flutter_launcher_icons
// handles the background colour separately via adaptive_icon_background.
// The foreground needs to be drawn in the safe zone (66dp out of 108dp = ~61%).
// So we render at a larger canvas with the content centred in the safe area.
await png(432, join(root, 'assets', 'images', 'melos_icon_foreground.png'));

// Android adaptive foreground drawables
await png(108, join(androidRes, 'drawable-mdpi',    'ic_launcher_foreground.png'));
await png(162, join(androidRes, 'drawable-hdpi',    'ic_launcher_foreground.png'));
await png(216, join(androidRes, 'drawable-xhdpi',   'ic_launcher_foreground.png'));
await png(324, join(androidRes, 'drawable-xxhdpi',  'ic_launcher_foreground.png'));
await png(432, join(androidRes, 'drawable-xxxhdpi', 'ic_launcher_foreground.png'));

// ── iOS App Icon sizes ─────────────────────────────────────────────────────
const iosAssets = join(root, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset');

await png(20,   join(iosAssets, 'Icon-App-20x20@1x.png'));
await png(40,   join(iosAssets, 'Icon-App-20x20@2x.png'));
await png(60,   join(iosAssets, 'Icon-App-20x20@3x.png'));
await png(29,   join(iosAssets, 'Icon-App-29x29@1x.png'));
await png(58,   join(iosAssets, 'Icon-App-29x29@2x.png'));
await png(87,   join(iosAssets, 'Icon-App-29x29@3x.png'));
await png(40,   join(iosAssets, 'Icon-App-40x40@1x.png'));
await png(80,   join(iosAssets, 'Icon-App-40x40@2x.png'));
await png(120,  join(iosAssets, 'Icon-App-40x40@3x.png'));
await png(50,   join(iosAssets, 'Icon-App-50x50@1x.png'));
await png(100,  join(iosAssets, 'Icon-App-50x50@2x.png'));
await png(57,   join(iosAssets, 'Icon-App-57x57@1x.png'));
await png(114,  join(iosAssets, 'Icon-App-57x57@2x.png'));
await png(120,  join(iosAssets, 'Icon-App-60x60@2x.png'));
await png(180,  join(iosAssets, 'Icon-App-60x60@3x.png'));
await png(72,   join(iosAssets, 'Icon-App-72x72@1x.png'));
await png(144,  join(iosAssets, 'Icon-App-72x72@2x.png'));
await png(76,   join(iosAssets, 'Icon-App-76x76@1x.png'));
await png(152,  join(iosAssets, 'Icon-App-76x76@2x.png'));
await png(167,  join(iosAssets, 'Icon-App-83.5x83.5@2x.png'));
await png(1024, join(iosAssets, 'Icon-App-1024x1024@1x.png'));

console.log('\nAll icons generated.');
