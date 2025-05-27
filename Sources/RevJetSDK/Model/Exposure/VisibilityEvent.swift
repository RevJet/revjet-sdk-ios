//
//  VisibilityEvent.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 19.03.2025.
//

import Foundation

package enum VisibilityEvent: String, Codable, CaseIterable {
  case adLoadStart = "ad_load_start"
  case adLoaded = "ad_loaded"
  case adClicked = "ad_clicked"
  case heatmapPixel = "heatmap_pixel"
  case adViewableShown = "ad_viewable_shown"
  case adViewable = "ad_viewable"
  case invisible = "ad_invisible"
  case firstQuartile = "ad_viewable_first_quartile"
  case midpoint = "ad_viewable_midpoint"
  case thirdQuartile = "ad_viewable_third_quartile"
  case complete = "ad_viewable_complete"
}
