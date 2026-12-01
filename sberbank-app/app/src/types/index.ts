export type Screen =
  | { name: "main" }
  | { name: "docs" }
  | { name: "create" }
  | { name: "products" }
  | { name: "agent" }
  | { name: "more" }
  | { name: "account"; id?: string }
  | { name: "statement" }
  | { name: "payment" }
  | { name: "erip" }
  | { name: "chat" }
  | { name: "notifications" }
  | { name: "contacts" }
  | { name: "settings" }
  | { name: "restrictions" }
  | { name: "rates" }
  | { name: "profile" };
