const path = require("path");
const sharp = require("sharp");

const artworkDir = __dirname;
const source = path.join(artworkDir, "brain-gym-icon.svg");
const output = path.join(artworkDir, "play-store-icon-512.png");

sharp(source)
  .resize(512, 512)
  .png({ compressionLevel: 9, palette: true })
  .toFile(output)
  .then(() => console.log(`Rendered ${output}`))
  .catch(error => {
    console.error(error);
    process.exitCode = 1;
  });
