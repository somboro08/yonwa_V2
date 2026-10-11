-- HEIC/HEIF photos are common outputs of mobile gallery pickers.
update storage.buckets
set allowed_mime_types = array[
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
  'video/mp4',
  'video/quicktime',
  'application/pdf'
]
where id = 'artisan-applications';
