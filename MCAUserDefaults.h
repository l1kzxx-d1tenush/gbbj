// MCAUserDefaults.h - the only two settings this project persists, kept in one place.
#pragma once

namespace mca_defaults {
int GetEnabled(void);
int GetMultiplier(void);
void SetEnabled(int on);
void SetMultiplier(int n);
}  // namespace mca_defaults
