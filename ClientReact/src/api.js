import { API_BASE_URL } from './config'

const TOKEN_KEY = 'token'

export const session = {
  exists: () => Boolean(localStorage.getItem(TOKEN_KEY)),
  start: (token) => localStorage.setItem(TOKEN_KEY, token),
  // clear() also removes what the pre-2.0 dashboard stored here
  end: () => localStorage.clear(),
}

/** Calls the server. Throws an Error with a message that is safe to show. */
export async function api(method, path, body) {
  const headers = {}
  const token = localStorage.getItem(TOKEN_KEY)
  if (token) headers.Authorization = `Bearer ${token}`
  if (body) headers['Content-Type'] = 'application/json'

  let response
  try {
    response = await fetch(API_BASE_URL + path, { method, headers, body: body && JSON.stringify(body) })
  } catch {
    throw new Error("We couldn't reach PantryLink. Check your connection and try again.")
  }

  const data = await response.json().catch(() => ({}))
  if (response.ok) return data

  const error = new Error(data.message || 'Something went wrong. Please try again.')
  error.signedOut = response.status === 401 || response.status === 422
  throw error
}
