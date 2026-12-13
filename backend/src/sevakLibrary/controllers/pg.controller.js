import * as pgService from '../services/pg.service.js'

export const list = async (req, res, next) => {
  try {
    const rows = await pgService.listRenters({ status: req.query.status, q: req.query.q })
    res.json({ success: true, data: rows })
  } catch (err) {
    next(err)
  }
}

export const get = async (req, res, next) => {
  try {
    res.json({ success: true, data: await pgService.getRenter(req.params.id) })
  } catch (err) {
    next(err)
  }
}

export const create = async (req, res, next) => {
  try {
    res.status(201).json({ success: true, data: await pgService.createRenter(req.body) })
  } catch (err) {
    next(err)
  }
}

export const importMany = async (req, res, next) => {
  try {
    const rows = Array.isArray(req.body?.rows) ? req.body.rows : []
    res.json({ success: true, data: await pgService.importRenters(rows) })
  } catch (err) {
    next(err)
  }
}

export const update = async (req, res, next) => {
  try {
    res.json({ success: true, data: await pgService.updateRenter(req.params.id, req.body) })
  } catch (err) {
    next(err)
  }
}

export const remove = async (req, res, next) => {
  try {
    await pgService.deleteRenter(req.params.id)
    res.json({ success: true, message: 'Renter deleted' })
  } catch (err) {
    next(err)
  }
}

export const collectRent = async (req, res, next) => {
  try {
    res.json({ success: true, data: await pgService.collectRent(req.params.id, req.body) })
  } catch (err) {
    next(err)
  }
}

export const checkout = async (req, res, next) => {
  try {
    res.json({ success: true, data: await pgService.checkoutRenter(req.params.id, req.body) })
  } catch (err) {
    next(err)
  }
}
