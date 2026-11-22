/// A v1 `state.json` written by the MVP 02 build on the owner's MacBook Air
/// (main, `Fixtures.mainDisplay`'s UUID) with the AW2724HF above it, after
/// `scripts/smoke.sh setup` and TextEdit snapped into a zone: workspace 1
/// shows TextEdit (zoned) and Calculator, workspace 2 holds a parked Finder
/// window, `previous` is set. The AW2724HF's UUID and the boot session are
/// placeholders. MVP 03 Issue 02's v1 to v2 migration tests decode it.
enum MVP02StateCapture {
    static let json = #"""
        {
          "bootSession" : 1763337600000000,
          "cleanShutdown" : false,
          "desk" : {
            "active" : 1,
            "previous" : 4,
            "view" : "normal"
          },
          "displays" : [
            {
              "frame" : {
                "height" : 956,
                "width" : 1470,
                "x" : 0,
                "y" : 0
              },
              "id" : {
                "index" : 0,
                "uuid" : "37D8832A-2D66-02CA-B9F7-8F30A301B230"
              },
              "isMain" : true,
              "visibleFrame" : {
                "height" : 803,
                "width" : 1470,
                "x" : 0,
                "y" : 87
              }
            },
            {
              "frame" : {
                "height" : 1080,
                "width" : 1920,
                "x" : -242,
                "y" : -1080
              },
              "id" : {
                "index" : 0,
                "uuid" : "00000000-0000-0000-0000-0000000000A2"
              },
              "isMain" : false,
              "visibleFrame" : {
                "height" : 996,
                "width" : 1920,
                "x" : -242,
                "y" : -996
              }
            }
          ],
          "nextIDs" : {
            "nextMember" : 184,
            "nextWindowKey" : 184,
            "nextWorkspace" : 34,
            "nextZone" : 125
          },
          "schemaVersion" : 1,
          "windows" : {
            "181" : {
              "binding" : {
                "pid" : 21691,
                "processStart" : 1795313637.170937,
                "windowID" : 344620
              },
              "display" : {
                "index" : 0,
                "uuid" : "37D8832A-2D66-02CA-B9F7-8F30A301B230"
              },
              "fingerprint" : {
                "app" : "com.apple.TextEdit",
                "title" : "Untitled 3"
              },
              "isLeftAlone" : false,
              "key" : 181,
              "visibility" : {
                "shown" : {
                  "frame" : {
                    "height" : 803,
                    "width" : 735,
                    "x" : 0,
                    "y" : 87
                  }
                }
              }
            },
            "182" : {
              "binding" : {
                "pid" : 22156,
                "processStart" : 1795313639.030393,
                "windowID" : 344630
              },
              "display" : {
                "index" : 0,
                "uuid" : "37D8832A-2D66-02CA-B9F7-8F30A301B230"
              },
              "fingerprint" : {
                "app" : "com.apple.calculator",
                "title" : "Calculator"
              },
              "isLeftAlone" : false,
              "key" : 182,
              "visibility" : {
                "shown" : {
                  "frame" : {
                    "height" : 408,
                    "width" : 230,
                    "x" : 1240,
                    "y" : 482
                  }
                }
              }
            },
            "183" : {
              "binding" : {
                "pid" : 74933,
                "processStart" : 1794956976.303256,
                "windowID" : 344633
              },
              "display" : {
                "index" : 0,
                "uuid" : "37D8832A-2D66-02CA-B9F7-8F30A301B230"
              },
              "fingerprint" : {
                "app" : "com.apple.finder",
                "title" : "Library"
              },
              "isLeftAlone" : false,
              "key" : 183,
              "parkedTopLeft" : [
                1469,
                838
              ],
              "visibility" : {
                "parked" : {
                  "lastShown" : {
                    "height" : 802,
                    "width" : 735,
                    "x" : 300,
                    "y" : 200
                  }
                }
              }
            }
          },
          "workspaces" : [
            {
              "arrangements" : {
                "37D8832A-2D66-02CA-B9F7-8F30A301B230#0" : {
                  "placements" : {

                  },
                  "zoneLayouts" : {
                    "37D8832A-2D66-02CA-B9F7-8F30A301B230#0" : {
                      "zones" : [
                        {
                          "id" : 64,
                          "rect" : {
                            "h" : 1,
                            "w" : 0.5,
                            "x" : 0,
                            "y" : 0
                          }
                        },
                        {
                          "id" : 65,
                          "rect" : {
                            "h" : 1,
                            "w" : 0.5,
                            "x" : 0.5,
                            "y" : 0
                          }
                        }
                      ]
                    }
                  }
                },
                "37D8832A-2D66-02CA-B9F7-8F30A301B230#0,00000000-0000-0000-0000-0000000000A2#0" : {
                  "placements" : {
                    "181" : {
                      "zone" : {
                        "display" : {
                          "index" : 0,
                          "uuid" : "37D8832A-2D66-02CA-B9F7-8F30A301B230"
                        },
                        "id" : 95
                      }
                    },
                    "182" : {
                      "free" : {
                        "display" : {
                          "index" : 0,
                          "uuid" : "37D8832A-2D66-02CA-B9F7-8F30A301B230"
                        },
                        "frame" : {
                          "height" : 408,
                          "width" : 230,
                          "x" : 1240,
                          "y" : 482
                        }
                      }
                    }
                  },
                  "zoneLayouts" : {
                    "37D8832A-2D66-02CA-B9F7-8F30A301B230#0" : {
                      "zones" : [
                        {
                          "id" : 95,
                          "rect" : {
                            "h" : 1,
                            "w" : 0.5,
                            "x" : 0,
                            "y" : 0
                          }
                        },
                        {
                          "id" : 96,
                          "rect" : {
                            "h" : 1,
                            "w" : 0.5,
                            "x" : 0.5,
                            "y" : 0
                          }
                        }
                      ]
                    }
                  }
                },
                "00000000-0000-0000-0000-0000000000A2#0" : {
                  "placements" : {

                  },
                  "zoneLayouts" : {
                    "00000000-0000-0000-0000-0000000000A2#0" : {
                      "zones" : [
                        {
                          "id" : 54,
                          "rect" : {
                            "h" : 1,
                            "w" : 0.5,
                            "x" : 0,
                            "y" : 0
                          }
                        },
                        {
                          "id" : 55,
                          "rect" : {
                            "h" : 1,
                            "w" : 0.5,
                            "x" : 0.5,
                            "y" : 0
                          }
                        }
                      ]
                    }
                  }
                }
              },
              "closedAppPolicy" : "showMissing",
              "id" : 1,
              "lastFocused" : 182,
              "members" : {
                "181" : {
                  "app" : "com.apple.TextEdit",
                  "id" : 181,
                  "window" : 181
                },
                "182" : {
                  "app" : "com.apple.calculator",
                  "id" : 182,
                  "window" : 182
                }
              },
              "name" : "Workspace 1",
              "number" : 1
            },
            {
              "arrangements" : {
                "37D8832A-2D66-02CA-B9F7-8F30A301B230#0" : {
                  "placements" : {

                  },
                  "zoneLayouts" : {
                    "37D8832A-2D66-02CA-B9F7-8F30A301B230#0" : {
                      "zones" : [
                        {
                          "id" : 49,
                          "rect" : {
                            "h" : 1,
                            "w" : 1,
                            "x" : 0,
                            "y" : 0
                          }
                        }
                      ]
                    }
                  }
                },
                "37D8832A-2D66-02CA-B9F7-8F30A301B230#0,00000000-0000-0000-0000-0000000000A2#0" : {
                  "placements" : {
                    "183" : {
                      "free" : {
                        "display" : {
                          "index" : 0,
                          "uuid" : "37D8832A-2D66-02CA-B9F7-8F30A301B230"
                        },
                        "frame" : {
                          "height" : 802,
                          "width" : 735,
                          "x" : 0,
                          "y" : 87
                        }
                      }
                    }
                  },
                  "zoneLayouts" : {
                    "37D8832A-2D66-02CA-B9F7-8F30A301B230#0" : {
                      "zones" : [
                        {
                          "id" : 123,
                          "rect" : {
                            "h" : 1,
                            "w" : 0.5,
                            "x" : 0,
                            "y" : 0
                          }
                        },
                        {
                          "id" : 124,
                          "rect" : {
                            "h" : 1,
                            "w" : 0.5,
                            "x" : 0.5,
                            "y" : 0
                          }
                        }
                      ]
                    }
                  }
                },
                "00000000-0000-0000-0000-0000000000A2#0" : {
                  "placements" : {

                  },
                  "zoneLayouts" : {
                    "00000000-0000-0000-0000-0000000000A2#0" : {
                      "zones" : [
                        {
                          "id" : 49,
                          "rect" : {
                            "h" : 1,
                            "w" : 1,
                            "x" : 0,
                            "y" : 0
                          }
                        }
                      ]
                    }
                  }
                }
              },
              "closedAppPolicy" : "showMissing",
              "id" : 4,
              "lastFocused" : 183,
              "members" : {
                "183" : {
                  "app" : "com.apple.finder",
                  "id" : 183,
                  "window" : 183
                }
              },
              "name" : "Workspace 3",
              "number" : 2
            },
            {
              "arrangements" : {
                "37D8832A-2D66-02CA-B9F7-8F30A301B230#0" : {
                  "placements" : {

                  },
                  "zoneLayouts" : {
                    "37D8832A-2D66-02CA-B9F7-8F30A301B230#0" : {
                      "zones" : [
                        {
                          "id" : 38,
                          "rect" : {
                            "h" : 1,
                            "w" : 1,
                            "x" : 0,
                            "y" : 0
                          }
                        }
                      ]
                    }
                  }
                },
                "37D8832A-2D66-02CA-B9F7-8F30A301B230#0,00000000-0000-0000-0000-0000000000A2#0" : {
                  "placements" : {

                  },
                  "zoneLayouts" : {
                    "37D8832A-2D66-02CA-B9F7-8F30A301B230#0" : {
                      "zones" : [
                        {
                          "id" : 38,
                          "rect" : {
                            "h" : 1,
                            "w" : 1,
                            "x" : 0,
                            "y" : 0
                          }
                        }
                      ]
                    }
                  }
                },
                "00000000-0000-0000-0000-0000000000A2#0" : {
                  "placements" : {

                  },
                  "zoneLayouts" : {
                    "00000000-0000-0000-0000-0000000000A2#0" : {
                      "zones" : [
                        {
                          "id" : 38,
                          "rect" : {
                            "h" : 1,
                            "w" : 1,
                            "x" : 0,
                            "y" : 0
                          }
                        }
                      ]
                    }
                  }
                }
              },
              "closedAppPolicy" : "showMissing",
              "id" : 3,
              "members" : {

              },
              "name" : "Workspace 2",
              "number" : 3
            }
          ]
        }
        """#
}
