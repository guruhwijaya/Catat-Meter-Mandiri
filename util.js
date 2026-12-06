// Kompres foto di HP sebelum diunggah, target maksimal ~300 KB.
// Mengecilkan dimensi lalu menurunkan kualitas JPEG bertahap.
export async function kompresFoto(file, maxKB = 300, maxDimensi = 1280) {
  const bitmap = await createImageBitmap(file);
  let { width, height } = bitmap;

  if (width > maxDimensi || height > maxDimensi) {
    const skala = maxDimensi / Math.max(width, height);
    width = Math.round(width * skala);
    height = Math.round(height * skala);
  }

  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  ctx.drawImage(bitmap, 0, 0, width, height);

  let kualitas = 0.8;
  let blob = await canvasToBlob(canvas, kualitas);

  while (blob.size / 1024 > maxKB && kualitas > 0.3) {
    kualitas -= 0.1;
    blob = await canvasToBlob(canvas, kualitas);
  }

  return blob;
}

function canvasToBlob(canvas, kualitas) {
  return new Promise((resolve) => {
    canvas.toBlob(resolve, 'image/jpeg', kualitas);
  });
}
