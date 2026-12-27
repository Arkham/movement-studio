export function mountLoader(host) {
  const element = document.createElement("progress");
  element.className = "loader";
  element.setAttribute("aria-label", "Loading the movement");
  host.append(element);
  return {
    element,
    update(part) {
      if (Number.isFinite(part)) element.value = Math.min(1, Math.max(0, part));
    },
    remove() {
      element.remove();
    },
  };
}

export function progressStream(response, onProgress, total) {
  const size = total || Number(response.headers?.get("content-length")) || 0;
  if (!response.body || !size) return response.body;
  let received = 0;
  return response.body.pipeThrough(
    new TransformStream({
      transform(chunk, out) {
        received += chunk.length;
        onProgress?.(Math.min(1, received / size));
        out.enqueue(chunk);
      },
    }),
  );
}

export async function readBytes(response, onProgress, total) {
  const stream = progressStream(response, onProgress, total);
  if (!stream) {
    const bytes = new Uint8Array(await response.arrayBuffer());
    onProgress?.(1);
    return bytes;
  }
  return new Uint8Array(await new Response(stream).arrayBuffer());
}
