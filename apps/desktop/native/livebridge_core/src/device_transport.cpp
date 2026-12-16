#include "livebridge/device_transport.h"

#include <algorithm>
#include <cctype>

namespace livebridge {

std::string TransportFromConnectorId(const std::string& connector_id) {
  std::string id = connector_id;
  std::transform(id.begin(), id.end(), id.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
  // A2DP (stereo) hangs off BTHENUM, hands-free off BTHHFENUM, LE Audio off BTHLEDEVICE.
  for (const char* bluetooth : {"bthenum", "bthhfenum", "bthledevice"}) {
    if (id.find(bluetooth) != std::string::npos) return "bluetooth";
  }
  if (id.find("usb") != std::string::npos) return "usb";
  return "other";
}

std::string FormFactorName(unsigned form_factor) {
  // EndpointFormFactor: Speakers = 1, Headphones = 3, Headset = 5.
  switch (form_factor) {
    case 1:
      return "speakers";
    case 3:
    case 5:
      return "headphones";
    default:
      return "other";
  }
}

}  // namespace livebridge
