import SwiftUI
import MapKit

struct Court: Identifiable {
    let id:Int, name:String, price:String, type:String, hours:String, entry:String, features:String, point:CLLocationCoordinate2D
    var city: String? = nil
}

func matches(_ c:Court,_ f:String,_ regular:Set<Int>,_ metres:Double)->Bool {
    f=="附近" || f==c.type || (f=="常打" && regular.contains(c.id)) || (f=="1 km 内" && metres<=1000)
}
