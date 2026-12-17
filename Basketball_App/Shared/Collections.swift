import SwiftUI

func toggle(_ set:inout Set<Int>,_ i:Int){ if !set.insert(i).inserted { set.remove(i) } }
