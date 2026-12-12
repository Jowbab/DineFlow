# DineFlow

DineFlow is a Flutter restaurant ordering app backed by Firebase Authentication
and Cloud Firestore.

The app supports Mix & Brew, Sabrinitea, and CoffeeTalk. Customers can search
and filter the live menu, create a cart for one restaurant at a time, choose a
payment method, place and track orders, and export a PDF receipt. Admins can
manage menu items and categories, process orders, and review completed sales.

Card and e-wallet selections currently record the customer's preferred
in-person payment method; they do not charge a payment provider. Order totals
are calculated by the client, so production payment processing should validate
prices and create orders in a trusted server-side function before accepting
online payments.
