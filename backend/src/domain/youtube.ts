const YOUTUBE_HOSTS = new Set([
  "youtube.com",
  "www.youtube.com",
  "m.youtube.com",
  "youtu.be",
  "www.youtu.be",
]);

export function extractYouTubeVideoId(value: string): string | null {
  try {
    const url = new URL(value);
    if (
      url.protocol !== "https:" ||
      url.username ||
      url.password ||
      url.port ||
      !YOUTUBE_HOSTS.has(url.hostname.toLowerCase())
    ) {
      return null;
    }

    let videoId = "";
    if (url.hostname.toLowerCase().endsWith("youtu.be")) {
      videoId = url.pathname.split("/").filter(Boolean)[0] ?? "";
    } else if (url.pathname === "/watch") {
      videoId = url.searchParams.get("v") ?? "";
    } else {
      const segments = url.pathname.split("/").filter(Boolean);
      if (segments.length === 2 && ["embed", "shorts"].includes(segments[0])) {
        videoId = segments[1];
      }
    }

    return /^[A-Za-z0-9_-]{11}$/.test(videoId) ? videoId : null;
  } catch {
    return null;
  }
}

export function youtubeThumbnailUrl(videoUrl: string): string {
  const videoId = extractYouTubeVideoId(videoUrl);
  if (!videoId) throw new TypeError("Invalid YouTube URL.");
  return `https://img.youtube.com/vi/${videoId}/hqdefault.jpg`;
}
