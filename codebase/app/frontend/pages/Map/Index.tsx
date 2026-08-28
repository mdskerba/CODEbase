import { Head, Link } from "@inertiajs/react";
import { useMemo, useState } from "react";
import { geoNaturalEarth1, geoPath, geoGraticule10 } from "d3-geo";
import { feature } from "topojson-client";
import type { FeatureCollection, Geometry } from "geojson";
import worldAtlas from "world-atlas/countries-110m.json";

interface CityPoint {
  id: string;
  name: string;
  country: string;
  lat: number;
  lng: number;
  count: number;
}

interface Props {
  cities: CityPoint[];
  hiddenCount: number;
  minimumPerCity: number;
  totalWithCity: number;
}

const WIDTH = 860;
const HEIGHT = 440;

/**
 * P1-4, rendered entirely offline.
 *
 * The basemap is a TopoJSON file bundled into our own build, projected with
 * d3-geo. Deliberately NOT MapLibre or any tile server: tiles are fetched per
 * pan and zoom, which would send every viewer's IP address to a third party
 * dozens of times per session — a processor, an AVV and very likely a
 * third-country transfer, for a map of a few hundred dots.
 */
export default function Index({ cities, hiddenCount, minimumPerCity, totalWithCity }: Props) {
  const [hovered, setHovered] = useState<CityPoint | null>(null);

  const { land, graticule, project } = useMemo(() => {
    const projection = geoNaturalEarth1().fitExtent(
      [
        [8, 8],
        [WIDTH - 8, HEIGHT - 8],
      ],
      { type: "Sphere" },
    );
    const path = geoPath(projection);

    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const collection = feature(worldAtlas as any, (worldAtlas as any).objects.countries) as unknown as FeatureCollection<Geometry>;

    return {
      land: collection.features.map((f) => path(f) ?? ""),
      graticule: path(geoGraticule10()) ?? "",
      project: projection,
    };
  }, []);

  const maxCount = Math.max(...cities.map((c) => c.count), 1);

  return (
    <>
      <Head title="Where everyone is — CODEbase" />
      <main className="mx-auto max-w-5xl px-6 pt-8 pb-12">
        {/* The bespoke "Directory" link that used to sit here is now in the nav. */}
        <h1 className="text-2xl font-semibold tracking-tight">Where everyone is</h1>
        <p className="mt-2 text-sm text-slate-600">
          {totalWithCity} member{totalWithCity === 1 ? "" : "s"} have said where they are.
        </p>

        <figure className="mt-8 overflow-x-auto">
          <svg
            viewBox={`0 0 ${WIDTH} ${HEIGHT}`}
            className="w-full min-w-[640px]"
            role="img"
            aria-label="World map showing where members are based"
          >
            <path d={graticule} fill="none" stroke="#e2e8f0" strokeWidth={0.5} />
            {land.map((d, index) => (
              <path key={index} d={d} fill="#f1f5f9" stroke="#cbd5e1" strokeWidth={0.5} />
            ))}

            {cities.map((city) => {
              const point = project([city.lng, city.lat]);
              if (!point) return null;

              // Area-proportional, not radius-proportional: scaling the radius
              // by count makes a city of 9 look 9x bigger than one of 1.
              const radius = 3 + Math.sqrt(city.count / maxCount) * 11;

              return (
                <g key={city.id}>
                  <circle
                    cx={point[0]}
                    cy={point[1]}
                    r={radius}
                    fill="#1e293b"
                    fillOpacity={0.65}
                    stroke="white"
                    strokeWidth={1}
                    onMouseEnter={() => setHovered(city)}
                    onMouseLeave={() => setHovered(null)}
                    className="cursor-pointer transition-[fill-opacity] hover:fill-opacity-90"
                  />
                  <title>
                    {city.name}, {city.country}: {city.count}
                  </title>
                </g>
              );
            })}
          </svg>
          <figcaption className="mt-2 text-xs text-slate-500">
            {hovered
              ? `${hovered.name}, ${hovered.country} — ${hovered.count} member${hovered.count === 1 ? "" : "s"}`
              : "Hover a dot for the city."}
          </figcaption>
        </figure>

        {hiddenCount > 0 && (
          <p className="mt-4 rounded-lg bg-slate-50 px-4 py-3 text-xs text-slate-600">
            {hiddenCount} member{hiddenCount === 1 ? " is" : "s are"} in a city with fewer than{" "}
            {minimumPerCity} people and {hiddenCount === 1 ? "is" : "are"} not shown. A single dot
            over a small town identifies a person rather than describing a place.
          </p>
        )}

        <section className="mt-10">
          <h2 className="text-xs font-medium uppercase tracking-wide text-slate-500">
            Cities
          </h2>
          <ul className="mt-3 grid gap-x-8 gap-y-1 text-sm sm:grid-cols-2">
            {cities.map((city) => (
              <li key={city.id} className="flex justify-between border-b border-slate-100 py-1">
                <Link href={`/?cities[]=${encodeURIComponent(city.name)}`} className="hover:underline">
                  {city.name}, {city.country}
                </Link>
                <span className="text-slate-500">{city.count}</span>
              </li>
            ))}
          </ul>
        </section>
      </main>
    </>
  );
}
