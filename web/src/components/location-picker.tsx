import { useEffect, useRef } from "react";
import L from "leaflet";
import "leaflet/dist/leaflet.css";

type LocationPickerProps = {
  latitude: number;
  longitude: number;
  onChange: (latitude: number, longitude: number) => void;
};

export function LocationPicker({ latitude, longitude, onChange }: LocationPickerProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const mapRef = useRef<L.Map | null>(null);
  const markerRef = useRef<L.Marker | null>(null);
  const onChangeRef = useRef(onChange);
  const initialPositionRef = useRef({ latitude, longitude });

  useEffect(() => {
    onChangeRef.current = onChange;
  }, [onChange]);

  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;

    const map = L.map(containerRef.current, { zoomControl: true }).setView(
      [initialPositionRef.current.latitude, initialPositionRef.current.longitude],
      13,
    );
    L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", {
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
      maxZoom: 19,
    }).addTo(map);

    const marker = L.marker(
      [initialPositionRef.current.latitude, initialPositionRef.current.longitude],
      { draggable: true },
    ).addTo(map);
    marker.on("dragend", () => {
      const position = marker.getLatLng();
      onChangeRef.current(position.lat, position.lng);
    });
    map.on("click", (event) => {
      marker.setLatLng(event.latlng);
      onChangeRef.current(event.latlng.lat, event.latlng.lng);
    });

    mapRef.current = map;
    markerRef.current = marker;
    window.setTimeout(() => map.invalidateSize(), 0);

    return () => {
      map.remove();
      mapRef.current = null;
      markerRef.current = null;
    };
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    const marker = markerRef.current;
    if (!map || !marker || !Number.isFinite(latitude) || !Number.isFinite(longitude)) return;
    const position = L.latLng(latitude, longitude);
    marker.setLatLng(position);
    map.panTo(position);
  }, [latitude, longitude]);

  return (
    <div className="overflow-hidden rounded-2xl border border-border bg-raised">
      <div ref={containerRef} className="h-72 w-full" />
      <p className="border-t border-border px-3 py-2 text-xs text-muted">
        Clique sur la carte ou déplace le marqueur pour choisir le lieu exact.
      </p>
    </div>
  );
}
