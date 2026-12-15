// Temperature sensors on Apple Silicon are only reachable through the private
// IOHIDEventSystem API. The declarations below are not in the public SDK.

#include "CSensors.h"
#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
#include <string.h>

typedef struct __IOHIDEventSystemClient *IOHIDEventSystemClientRef;
typedef struct __IOHIDServiceClient *IOHIDServiceClientRef;
typedef struct __IOHIDEvent *IOHIDEventRef;

extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreate(CFAllocatorRef allocator);
extern int IOHIDEventSystemClientSetMatching(IOHIDEventSystemClientRef client, CFDictionaryRef match);
extern CFArrayRef IOHIDEventSystemClientCopyServices(IOHIDEventSystemClientRef client);
extern CFTypeRef IOHIDServiceClientCopyProperty(IOHIDServiceClientRef service, CFStringRef key);
extern IOHIDEventRef IOHIDServiceClientCopyEvent(IOHIDServiceClientRef service, int64_t type, int32_t options, int64_t timestamp);
extern double IOHIDEventGetFloatValue(IOHIDEventRef event, int32_t field);

enum {
    kHIDPageAppleVendor = 0xff00,
    kHIDUsageTemperatureSensor = 5,
    kIOHIDEventTypeTemperature = 15,
};
#define kTemperatureField (kIOHIDEventTypeTemperature << 16)

static IOHIDEventSystemClientRef sharedClient(void) {
    static IOHIDEventSystemClientRef client = NULL;
    if (client) return client;

    client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
    if (!client) return NULL;

    int page = kHIDPageAppleVendor, usage = kHIDUsageTemperatureSensor;
    CFNumberRef pageNum = CFNumberCreate(NULL, kCFNumberIntType, &page);
    CFNumberRef usageNum = CFNumberCreate(NULL, kCFNumberIntType, &usage);
    const void *keys[] = {CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage")};
    const void *values[] = {pageNum, usageNum};
    CFDictionaryRef match = CFDictionaryCreate(NULL, keys, values, 2,
                                               &kCFTypeDictionaryKeyCallBacks,
                                               &kCFTypeDictionaryValueCallBacks);
    IOHIDEventSystemClientSetMatching(client, match);
    CFRelease(match);
    CFRelease(pageNum);
    CFRelease(usageNum);
    return client;
}

// Sensor names differ per chip generation: "pACC/eACC MTR Temp Sensor" on M1,
// "PMU tdie" on later chips.
static int isCPUSensor(const char *name) {
    return strstr(name, "tdie") || strstr(name, "pACC") || strstr(name, "eACC");
}

static int isIgnoredSensor(const char *name) {
    return strstr(name, "NAND") || strstr(name, "battery") || strstr(name, "tcal");
}

static double scan(int dump) {
    IOHIDEventSystemClientRef client = sharedClient();
    if (!client) return -1;
    CFArrayRef services = IOHIDEventSystemClientCopyServices(client);
    if (!services) return -1;

    double cpuMax = -1, anyMax = -1;
    CFIndex count = CFArrayGetCount(services);
    for (CFIndex i = 0; i < count; i++) {
        IOHIDServiceClientRef service = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(services, i);

        char name[128] = "";
        CFTypeRef product = IOHIDServiceClientCopyProperty(service, CFSTR("Product"));
        if (product) {
            if (CFGetTypeID(product) == CFStringGetTypeID()) {
                CFStringGetCString((CFStringRef)product, name, sizeof(name), kCFStringEncodingUTF8);
            }
            CFRelease(product);
        }

        IOHIDEventRef event = IOHIDServiceClientCopyEvent(service, kIOHIDEventTypeTemperature, 0, 0);
        if (!event) continue;
        double value = IOHIDEventGetFloatValue(event, kTemperatureField);
        CFRelease(event);

        if (dump) printf("  %-32s %6.1f\n", name, value);
        if (value <= 0 || value > 150) continue;

        if (isCPUSensor(name)) {
            if (value > cpuMax) cpuMax = value;
        } else if (!isIgnoredSensor(name)) {
            if (value > anyMax) anyMax = value;
        }
    }
    CFRelease(services);
    return cpuMax > 0 ? cpuMax : anyMax;
}

double SliverCPUTemperature(void) {
    return scan(0);
}

void SliverDumpTemperatures(void) {
    double result = scan(1);
    printf("  -> CPU temperature: %.1f\n", result);
}
