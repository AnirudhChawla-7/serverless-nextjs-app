const express = require('express');
const { Storage } = require('@google-cloud/storage');
const sharp = require('sharp');

const app = express();
const storage = new Storage();
const BUCKET_NAME = process.env.GCS_BUCKET_NAME;

app.get('/_next/image', async (req, res) => {
  const { url, w, q } = req.query;

  if (!url || !w) {
    return res.status(400).send('Missing required parameters: url and w');
  }

  try {
    // URL se leading slash aur public prefix saaf karna
    const filePath = url.replace(/^\/(public\/)?/, '');
    const bucket = storage.bucket(BUCKET_NAME);
    const file = bucket.file(filePath);

    // GCS Bucket mein original image check karna
    const [exists] = await file.exists();
    if (!exists) {
      return res.status(404).send('Original asset not found in Cloud Storage');
    }

    const [fileBuffer] = await file.download();
    const width = parseInt(w, 10);
    const quality = parseInt(q, 10) || 75;

    // Image ko optimize aur modern webp format mein convert karna
    const optimizedBuffer = await sharp(fileBuffer)
      .resize({ width, withoutEnlargement: true })
      .webp({ quality })
      .toBuffer();

    // Headers set karna taaki CDN isko lambe samay tak cache rakhe
    res.setHeader('Content-Type', 'image/webp');
    res.setHeader('Cache-Control', 'public, max-age=31536000, immutable');
    return res.send(optimizedBuffer);

  } catch (error) {
    console.error('Image optimization failed:', error);
    return res.status(500).send('Internal Server Error during processing');
  }
});

const PORT = process.env.PORT || 8080;
app.listen(PORT, () => console.log(`Image service active on port ${PORT}`));