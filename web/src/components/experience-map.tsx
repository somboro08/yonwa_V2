type ExperienceMapProps = {
  latitude: number;
  longitude: number;
  title: string;
  city: string;
};

export function ExperienceMap({ latitude, longitude, title, city }: ExperienceMapProps) {
  const padding = 0.035;
  const bbox = [
    longitude - padding,
    latitude - padding,
    longitude + padding,
    latitude + padding,
  ]
    .map((value) => value.toFixed(6))
    .join("%2C");
  const marker = `${latitude.toFixed(6)}%2C${longitude.toFixed(6)}`;
  const mapUrl = `https://www.openstreetmap.org/export/embed.html?bbox=${bbox}&layer=mapnik&marker=${marker}`;
  const directionsUrl = `https://www.openstreetmap.org/?mlat=${latitude}&mlon=${longitude}#map=14/${latitude}/${longitude}`;

  return (
    <div className="overflow-hidden rounded-[28px] bg-surface shadow-[var(--shadow-border)]">
      <iframe
        title={`Carte de ${title}`}
        src={mapUrl}
        loading="lazy"
        referrerPolicy="no-referrer-when-downgrade"
        className="h-64 w-full border-0 md:h-80"
      />
      <div className="flex items-center justify-between gap-4 px-4 py-3">
        <p className="text-sm text-muted">{city}, Bénin</p>
        <a
          href={directionsUrl}
          target="_blank"
          rel="noreferrer"
          className="shrink-0 text-sm font-medium text-primary hover:underline"
        >
          Ouvrir la carte
        </a>
      </div>
    </div>
  );
}
