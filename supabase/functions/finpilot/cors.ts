// Published frontend addresses remain available if a deployment only configures
// one of them in ALLOWED_ORIGINS. Extra origins still require an explicit entry.
export function allowedOrigins(configured?: string): string[] {
  return [...new Set([
    "https://vadarod-hackathon-pi.vercel.app",
    "https://vadarod-hackathon-production.up.railway.app",
    ...(configured || "http://localhost:3000").split(",").map(s => s.trim()),
  ].filter(Boolean))];
}
