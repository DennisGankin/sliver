#ifndef CSENSORS_H
#define CSENSORS_H

/// Hottest CPU die temperature in °C, or a negative value if no sensor could be read.
double SliverCPUTemperature(void);

/// Prints every temperature sensor and its reading to stdout (for debugging).
void SliverDumpTemperatures(void);

#endif
