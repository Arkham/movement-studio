import { availableParallelism, totalmem } from "node:os";

export function workerCount({
  reserve = 0,
  max = 10,
  bytesPerWorker = 2 * 1024 ** 3,
} = {}) {
  const memory = Math.min(totalmem(), process.constrainedMemory() || Infinity);
  const count = Number(
    process.env.CAD_WORKERS ??
      Math.max(
        1,
        Math.min(
          max,
          availableParallelism() - reserve,
          Math.floor(memory / bytesPerWorker),
        ),
      ),
  );
  if (!Number.isInteger(count) || count < 1 || count > 32)
    throw Error("CAD_WORKERS must be an integer from 1 to 32");
  return count;
}
