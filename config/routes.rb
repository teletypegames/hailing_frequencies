# frozen_string_literal: true

HailingFrequencies::Engine.routes.draw do
  defaults format: false do
    post "inbox", to: "inboxes#create", as: :shared_inbox
    get  "actors/:id", to: "actors#show", constraints: { id: /\d+/ }, as: :actor
    get  "actors/:id/outbox", to: "outboxes#show", constraints: { id: /\d+/ }
    get  "actors/:id/followers", to: "collections#followers", constraints: { id: /\d+/ }
    get  "actors/:id/following", to: "collections#following", constraints: { id: /\d+/ }
    post "actors/:id/inbox", to: "inboxes#create", constraints: { id: /\d+/ }
    get  "items/:id", to: "items#show", constraints: { id: /\d+/ }
    get  "items/:id/activity", to: "items#activity", constraints: { id: /\d+/ }
  end
end
