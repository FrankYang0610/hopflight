# *HopFlight*: Intelligent Multi-Stop Flight Route Planner & Booking System

Standard flight search engines usually prioritize direct flights or conventional connecting routes. However, flights between some cities can be very inconvenient (for example, from Hong Kong to Unalaska, Alaska), requiring two or three transfers, or even more (e.g., from Hong Kong to Los Angeles, then to Seattle, Anchorage, and finally Unalaska).

![Example multi-stop flight route from Hong Kong to Unalaska via Los Angeles, Seattle, and Anchorage](./outline_photo.png)

This project aims to develop an app that allows users to enter their departure and destination cities. The app will use publicly available civil aviation data to automatically find feasible routes through multiple airports (for example, Duffel API is a good choice), while considering the total price, flight time, and layover time of different routes (which should be neither too long nor too short).

In addition, the app may support some additional features, such as a well-designed interactive map and notifications about transit visa requirements or transfers between airports (applicable in certain countries).

Finally, the app will allow users to go through the entire flight booking process. However, since this is a course project, it will not connect to real airline APIs, so users will not be able to actually purchase tickets.

We plan to focus mainly on iOS development, using Swift with frontend frameworks such as SwiftUI and UIKit. For the backend, We're considering using Python with either Django or Flask, but we have not made a final decision yet.
