# frozen_string_literal: true

HailingFrequencies::Engine.routes.draw do
  defaults format: false do
    post "inbox", to: "inboxes#create", as: :shared_inbox
    get  "actors/:id", to: "actors#show", constraints: { id: /\d+/ }, as: :actor
    get  "actors/:id/outbox", to: "outboxes#show", constraints: { id: /\d+/ }
    get  "actors/:id/followers", to: "followers#show", constraints: { id: /\d+/ }
    get  "actors/:id/following", to: "followings#show", constraints: { id: /\d+/ }
    post "actors/:id/inbox", to: "inboxes#create", constraints: { id: /\d+/ }
    get  "items/:id", to: "items#show", constraints: { id: /\d+/ }
    get  "items/:id/activity", to: "activities#show", constraints: { id: /\d+/ }
  end
end
