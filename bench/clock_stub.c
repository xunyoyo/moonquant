#include <stdint.h>
#include <time.h>

/* CPU time consumed by the calling thread, in nanoseconds. */
int64_t mq_thread_cpu_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_THREAD_CPUTIME_ID, &ts);
  return (int64_t)ts.tv_sec * 1000000000LL + (int64_t)ts.tv_nsec;
}
