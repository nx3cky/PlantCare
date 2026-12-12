-- Plant Care: хмарне сховище фото в Supabase Storage.
-- Публічний bucket: файли читаються за посиланням без автентифікації;
-- розмір файлу – до 5 МБ, дозволено лише зображення.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('plant-photos', 'plant-photos', true, 5242880, array['image/jpeg', 'image/png', 'image/webp']);

-- Політики SELECT немає навмисно: файли публічного bucket'а віддаються
-- за прямим посиланням (getPublicUrl) без перевірки політик, а політика
-- SELECT дозволила б будь-кому отримати список усіх файлів bucket'а.

-- Завантаження нових файлів без автентифікації Supabase (користувачі входять
-- через Firebase Auth) – дозволено методичними вказівками для навчального
-- проєкту. Обмеження: лише цей bucket, шлях users/{uid}/{plants|entries|avatar}/…
-- і розширення зображень. Оновлення та видалення файлів заборонені (політик немає).
create policy "plant-photos: upload images"
on storage.objects for insert
to anon, authenticated
with check (
  bucket_id = 'plant-photos'
  and (storage.foldername(name))[1] = 'users'
  and (storage.foldername(name))[3] in ('plants', 'entries', 'avatar')
  and lower(storage.extension(name)) in ('jpg', 'jpeg', 'png', 'webp')
);
